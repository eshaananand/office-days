// Run with: node --test server/test
import assert from 'node:assert/strict';
import { test } from 'node:test';

import worker, { tick } from '../src/index.js';
import { isDue, localParts, normalizeSchedule } from '../src/schedule.js';
import { vapidAuthorization } from '../src/vapid.js';

const TZ = 'Asia/Kolkata'; // UTC+5:30, no daylight saving
const APPLE = 'https://web.push.apple.com/QExampleToken';

/** A UTC instant for a given India wall-clock time. */
const ist = (y, m, d, hh, mm) => new Date(Date.UTC(y, m - 1, d, hh, mm) - 5.5 * 3600 * 1000);

const weekdaysAt10 = (extra = {}) => ({
  schedule: {
    enabled: true,
    hour: 10,
    minute: 0,
    weekdays: [1, 2, 3, 4, 5],
    months: Object.fromEntries([...Array(12)].map((_, i) => [String(i + 1), [1, [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][i]]])),
  },
  tz: TZ,
  loggedDate: null,
  lastSent: null,
  subscription: { endpoint: APPLE },
  ...extra,
});

test('localParts converts to the subscriber time zone', () => {
  // 9 Dec 2026 04:35 UTC is 10:05 in India, a Wednesday.
  const p = localParts(new Date(Date.UTC(2026, 11, 9, 4, 35)), TZ);
  assert.deepEqual(p, { year: 2026, month: 12, day: 9, hour: 10, minute: 5, weekday: 3, key: '2026-12-09' });
  // Late evening UTC is already the next day in India.
  assert.equal(localParts(new Date(Date.UTC(2026, 11, 9, 20, 0)), TZ).key, '2026-12-10');
  // Unknown zone falls back to UTC instead of throwing.
  assert.equal(localParts(new Date(Date.UTC(2026, 11, 9, 20, 0)), 'Not/AZone').hour, 20);
});

test('isDue fires at the chosen time and inside the catch-up window only', () => {
  const e = weekdaysAt10();
  assert.equal(isDue(e, ist(2026, 12, 9, 9, 59)), false, 'a minute early');
  assert.equal(isDue(e, ist(2026, 12, 9, 10, 0)), true, 'on time');
  assert.equal(isDue(e, ist(2026, 12, 9, 10, 1)), false, 'the minute after is skipped (see isDue)');
  assert.equal(isDue(e, ist(2026, 12, 9, 10, 2)), true, 'catch-up for a missed run');
  assert.equal(isDue(e, ist(2026, 12, 9, 10, 9)), true, 'late cron, still inside window');
  assert.equal(isDue(e, ist(2026, 12, 9, 10, 10)), false, 'window over');
  assert.equal(isDue(e, ist(2026, 12, 9, 18, 0)), false, 'evening');
});

test('isDue respects weekdays, months and date ranges', () => {
  assert.equal(isDue(weekdaysAt10(), ist(2026, 12, 12, 10, 0)), false, 'Saturday');
  const noJune = weekdaysAt10();
  delete noJune.schedule.months['6'];
  assert.equal(isDue(noJune, ist(2026, 6, 10, 10, 0)), false, 'June switched off');
  const augSecondHalf = weekdaysAt10();
  augSecondHalf.schedule.months['8'] = [15, 31];
  assert.equal(isDue(augSecondHalf, ist(2026, 8, 14, 10, 0)), false, '14 Aug is before the range');
  assert.equal(isDue(augSecondHalf, ist(2026, 8, 17, 10, 0)), true, '17 Aug (Monday) is inside');
  assert.equal(isDue(augSecondHalf, ist(2026, 8, 31, 10, 0)), true, '31 Aug (Monday) is the last day');
});

test('isDue skips when off, already logged or already sent today', () => {
  const at = ist(2026, 12, 9, 10, 0);
  const off = weekdaysAt10();
  off.schedule.enabled = false;
  assert.equal(isDue(off, at), false);
  assert.equal(isDue(weekdaysAt10({ loggedDate: '2026-12-09' }), at), false, 'logged today');
  assert.equal(isDue(weekdaysAt10({ loggedDate: '2026-12-08' }), at), true, 'logged yesterday');
  assert.equal(isDue(weekdaysAt10({ lastSent: '2026-12-09' }), at), false, 'sent today');
});

test('normalizeSchedule cleans input and rejects nonsense', () => {
  assert.equal(normalizeSchedule(null), null);
  assert.equal(normalizeSchedule({ hour: 25, minute: 0, weekdays: [] }), null);
  assert.equal(normalizeSchedule({ hour: 10, minute: 0, weekdays: 'mon' }), null);
  const s = normalizeSchedule({
    enabled: true,
    hour: 9,
    minute: 30,
    weekdays: [5, 1, 1, 9, 'x'],
    months: { 2: [1, 30], 8: [15, 31], 13: [1, 2], 4: [20, 10], 6: [1, 30] },
  });
  assert.deepEqual(s, {
    enabled: true,
    hour: 9,
    minute: 30,
    weekdays: [1, 5],
    months: { 6: [1, 30], 8: [15, 31] }, // Feb 30, month 13 and a backwards range are dropped
  });
});

// --- VAPID -----------------------------------------------------------------

async function newKeys() {
  const pair = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const privateJwk = JSON.stringify(await crypto.subtle.exportKey('jwk', pair.privateKey));
  const raw = new Uint8Array(await crypto.subtle.exportKey('raw', pair.publicKey));
  const publicKey = Buffer.from(raw).toString('base64url');
  return { pair, privateJwk, publicKey };
}

test('vapidAuthorization produces a JWT the public key verifies', async () => {
  const { pair, privateJwk, publicKey } = await newKeys();
  const now = Date.UTC(2026, 11, 9);
  const value = await vapidAuthorization(APPLE, { privateJwk, publicKey, subject: 'https://example.com/', now });
  const match = /^vapid t=([\w-]+)\.([\w-]+)\.([\w-]+), k=([\w-]+)$/.exec(value);
  assert.ok(match, 'header has the vapid t=…, k=… shape');
  const [, header, claims, signature, k] = match;
  assert.equal(k, publicKey);
  assert.deepEqual(JSON.parse(Buffer.from(header, 'base64url')), { typ: 'JWT', alg: 'ES256' });
  assert.deepEqual(JSON.parse(Buffer.from(claims, 'base64url')), {
    aud: 'https://web.push.apple.com',
    exp: now / 1000 + 12 * 3600,
    sub: 'https://example.com/',
  });
  const ok = await crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' },
    pair.publicKey,
    Buffer.from(signature, 'base64url'),
    new TextEncoder().encode(`${header}.${claims}`),
  );
  assert.equal(ok, true);
});

// --- The worker end to end, with a fake KV and a fake push service ----------

function fakeEnv(keys) {
  const store = new Map();
  return {
    ALLOWED_ORIGINS: 'https://eshaananand.github.io',
    VAPID_PRIVATE_JWK: keys.privateJwk,
    VAPID_PUBLIC_KEY: keys.publicKey,
    VAPID_SUBJECT: 'https://example.com/',
    SUBS: {
      get: async (k) => (store.has(k) ? JSON.parse(store.get(k)) : null),
      put: async (k, v) => void store.set(k, v),
    },
    peek: () => JSON.parse(store.get('subs') ?? '{}'),
  };
}

const post = (path, body, origin = 'https://eshaananand.github.io') =>
  new Request(`https://reminder.example${path}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(origin ? { Origin: origin } : {}) },
    body: JSON.stringify(body),
  });

test('sync stores a device, cron pushes once, unsubscribe removes it', async (t) => {
  const env = fakeEnv(await newKeys());
  const pushes = [];
  t.mock.method(globalThis, 'fetch', async (url, init) => {
    pushes.push({ url, init });
    return new Response(null, { status: 201 });
  });

  const body = { subscription: { endpoint: APPLE, keys: { p256dh: 'x', auth: 'y' } }, tz: TZ, loggedDate: null, schedule: weekdaysAt10().schedule };
  const res = await worker.fetch(post('/sync', body), env);
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('Access-Control-Allow-Origin'), 'https://eshaananand.github.io');
  const [entry] = Object.values(env.peek());
  assert.deepEqual(entry.subscription, { endpoint: APPLE }, 'only the endpoint is kept');
  assert.equal(entry.tz, TZ);

  assert.equal(await tick(env, ist(2026, 12, 9, 9, 0)), 0, 'nothing before the time');
  assert.equal(await tick(env, ist(2026, 12, 9, 10, 0)), 1, 'one push at 10:00');
  assert.equal(await tick(env, ist(2026, 12, 9, 10, 1)), 0, 'not again the next minute');
  assert.equal(pushes.length, 1);
  assert.equal(pushes[0].url, APPLE);
  assert.match(pushes[0].init.headers.Authorization, /^vapid t=.+, k=.+$/);
  assert.equal(pushes[0].init.body, undefined, 'no payload');
  assert.equal(Object.values(env.peek())[0].lastSent, '2026-12-09');
  assert.equal(await tick(env, ist(2026, 12, 10, 10, 0)), 1, 'fires again the next day');

  // Logging the day (a re-sync with loggedDate) silences that day.
  await worker.fetch(post('/sync', { ...body, loggedDate: '2026-12-11' }), env);
  assert.equal(await tick(env, ist(2026, 12, 11, 10, 0)), 0, 'already logged');

  const test = await worker.fetch(post('/test', { endpoint: APPLE }), env);
  assert.deepEqual(await test.json(), { ok: true, pushStatus: 201 });

  await worker.fetch(post('/unsubscribe', { endpoint: APPLE }), env);
  assert.deepEqual(env.peek(), {});
});

test('a subscription the browser dropped is removed', async (t) => {
  const env = fakeEnv(await newKeys());
  t.mock.method(globalThis, 'fetch', async () => new Response(null, { status: 410 }));
  await worker.fetch(post('/sync', { subscription: { endpoint: APPLE }, tz: TZ, schedule: weekdaysAt10().schedule }), env);
  assert.equal(await tick(env, ist(2026, 12, 9, 10, 0)), 0);
  assert.deepEqual(env.peek(), {});
});

test('bad input and foreign origins are refused', async () => {
  const env = fakeEnv(await newKeys());
  const good = { subscription: { endpoint: APPLE }, tz: TZ, schedule: weekdaysAt10().schedule };
  const evil = await worker.fetch(post('/sync', { ...good, subscription: { endpoint: 'https://evil.example/hook' } }), env);
  assert.equal(evil.status, 400, 'endpoint must be a real push service');
  assert.equal((await worker.fetch(post('/sync', { ...good, tz: 'Mars/Phobos' }), env)).status, 400);
  assert.equal((await worker.fetch(post('/sync', { ...good, schedule: { hour: 99 } }), env)).status, 400);
  assert.equal((await worker.fetch(post('/sync', good, 'https://someone-else.example'), env)).status, 403);
  assert.equal((await worker.fetch(post('/test', { endpoint: APPLE }), env)).status, 404, 'test only for known devices');
  assert.deepEqual(env.peek(), {});
});
