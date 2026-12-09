// Office Days reminder service (Cloudflare Worker).
//
// The app is a static web page, and a web page on a phone cannot schedule
// its own notifications. So the app tells this worker "remind this device at
// 10:00 on these days", and a cron trigger wakes the worker every minute to
// send a Web Push to whoever is due.
//
// What it stores (one KV key, "subs"): per device, its push subscription,
// its schedule and time zone, the last day it logged, and the last day a
// reminder was sent. No names, no office days history, no location.
//
// The push carries no payload: the app's service worker shows a fixed
// "At the office today?" notification, so nothing needs encrypting.

import { isDue, localParts, normalizeSchedule, validTimeZone } from './schedule.js';
import { vapidAuthorization } from './vapid.js';

const KEY = 'subs';
const MAX_SUBSCRIBERS = 25;
const MAX_BODY_BYTES = 8 * 1024;

// Only real browser push services may be used as endpoints, so this worker
// cannot be pointed at arbitrary URLs.
const PUSH_HOSTS = [
  /(^|\.)push\.apple\.com$/,
  /^fcm\.googleapis\.com$/,
  /(^|\.)push\.services\.mozilla\.com$/,
  /(^|\.)notify\.windows\.com$/,
];

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin');
    const allowed = allowedOrigins(env);
    const cors = corsHeaders(origin, allowed);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (origin && !allowed.includes(origin)) return json({ error: 'origin not allowed' }, 403, cors);

    const path = new URL(request.url).pathname;
    try {
      if (request.method === 'GET' && path === '/') {
        return json({ ok: true, service: 'office-days-reminder' }, 200, cors);
      }
      if (request.method === 'POST' && path === '/sync') {
        return json(...(await sync(await readBody(request), env)), cors);
      }
      if (request.method === 'POST' && path === '/unsubscribe') {
        return json(...(await unsubscribe(await readBody(request), env)), cors);
      }
      if (request.method === 'POST' && path === '/test') {
        return json(...(await sendTest(await readBody(request), env)), cors);
      }
      return json({ error: 'not found' }, 404, cors);
    } catch (err) {
      const status = err instanceof BadRequest ? 400 : 500;
      return json({ error: status === 400 ? err.message : 'server error' }, status, cors);
    }
  },

  async scheduled(event, env, ctx) {
    ctx.waitUntil(tick(env, new Date(event.scheduledTime)));
  },
};

/** Cron: send a reminder to every subscriber that is due right now. */
export async function tick(env, now) {
  const subs = await load(env);
  const sentTo = {};
  const gone = [];
  for (const [id, entry] of Object.entries(subs)) {
    if (!isDue(entry, now)) continue;
    const status = await push(entry.subscription.endpoint, env);
    if (status === 404 || status === 410) {
      gone.push(id); // the browser dropped this subscription
    } else if (status >= 200 && status < 300) {
      sentTo[id] = localParts(now, entry.tz).key;
    }
    // Any other status: leave it, a later minute retries inside the window.
  }
  const sent = Object.keys(sentTo).length;
  if (!sent && !gone.length) return 0;
  // Re-read before writing so a settings change saved meanwhile is kept.
  const fresh = await load(env);
  for (const id of gone) delete fresh[id];
  for (const [id, day] of Object.entries(sentTo)) if (fresh[id]) fresh[id].lastSent = day;
  await save(env, fresh);
  return sent;
}

async function sync(body, env) {
  const endpoint = body?.subscription?.endpoint;
  if (!validEndpoint(endpoint)) throw new BadRequest('bad subscription');
  const schedule = normalizeSchedule(body.schedule);
  if (!schedule) throw new BadRequest('bad schedule');
  if (!validTimeZone(body.tz)) throw new BadRequest('bad time zone');
  const loggedDate = /^\d{4}-\d{2}-\d{2}$/.test(body.loggedDate ?? '') ? body.loggedDate : null;

  const subs = await load(env);
  const id = await idFor(endpoint);
  if (!subs[id] && Object.keys(subs).length >= MAX_SUBSCRIBERS) return [{ error: 'full' }, 507];
  subs[id] = {
    subscription: { endpoint },
    schedule,
    tz: body.tz,
    loggedDate,
    lastSent: subs[id]?.lastSent ?? null,
  };
  await save(env, subs);
  return [{ ok: true }, 200];
}

async function unsubscribe(body, env) {
  if (!validEndpoint(body?.endpoint)) throw new BadRequest('bad endpoint');
  const subs = await load(env);
  const id = await idFor(body.endpoint);
  if (subs[id]) {
    delete subs[id];
    await save(env, subs);
  }
  return [{ ok: true }, 200];
}

async function sendTest(body, env) {
  if (!validEndpoint(body?.endpoint)) throw new BadRequest('bad endpoint');
  const subs = await load(env);
  const entry = subs[await idFor(body.endpoint)];
  if (!entry) return [{ error: 'unknown device' }, 404]; // only devices that subscribed here
  const status = await push(entry.subscription.endpoint, env);
  return [{ ok: status >= 200 && status < 300, pushStatus: status }, 200];
}

/** One payload-less Web Push. Returns the push service's HTTP status. */
async function push(endpoint, env) {
  const authorization = await vapidAuthorization(endpoint, {
    privateJwk: env.VAPID_PRIVATE_JWK,
    publicKey: env.VAPID_PUBLIC_KEY,
    subject: env.VAPID_SUBJECT,
  });
  try {
    const res = await fetch(endpoint, {
      method: 'POST',
      headers: { Authorization: authorization, TTL: '3600', Urgency: 'normal', 'Content-Length': '0' },
    });
    return res.status;
  } catch {
    return 0;
  }
}

function validEndpoint(endpoint) {
  if (typeof endpoint !== 'string' || endpoint.length > 1024) return false;
  try {
    const url = new URL(endpoint);
    return url.protocol === 'https:' && PUSH_HOSTS.some((re) => re.test(url.hostname));
  } catch {
    return false;
  }
}

async function idFor(endpoint) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(endpoint));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('').slice(0, 32);
}

async function load(env) {
  return (await env.SUBS.get(KEY, 'json')) ?? {};
}

async function save(env, subs) {
  await env.SUBS.put(KEY, JSON.stringify(subs));
}

class BadRequest extends Error {}

async function readBody(request) {
  const text = await request.text();
  if (text.length > MAX_BODY_BYTES) throw new BadRequest('too large');
  try {
    return JSON.parse(text);
  } catch {
    throw new BadRequest('bad json');
  }
}

function allowedOrigins(env) {
  return (env.ALLOWED_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean);
}

function corsHeaders(origin, allowed) {
  const headers = { Vary: 'Origin' };
  if (origin && allowed.includes(origin)) {
    headers['Access-Control-Allow-Origin'] = origin;
    headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS';
    headers['Access-Control-Allow-Headers'] = 'Content-Type';
    headers['Access-Control-Max-Age'] = '86400';
  }
  return headers;
}

function json(body, status, headers) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...headers },
  });
}
