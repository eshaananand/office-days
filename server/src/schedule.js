// Pure scheduling logic for the reminder: no network and no storage, so it
// can be unit tested with plain node (see ../test).

const MONTH_DAYS = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/** True when `tz` is a time zone name this runtime understands. */
export function validTimeZone(tz) {
  if (typeof tz !== 'string' || !tz) return false;
  try {
    new Intl.DateTimeFormat('en-GB', { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

/**
 * The wall-clock date and time of `date` in the IANA time zone `tz`.
 * weekday is 1 (Monday) … 7 (Sunday); key is "YYYY-MM-DD".
 */
export function localParts(date, tz) {
  const fmt = new Intl.DateTimeFormat('en-GB', {
    timeZone: validTimeZone(tz) ? tz : 'UTC',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    weekday: 'short',
    hourCycle: 'h23',
  });
  const p = Object.fromEntries(fmt.formatToParts(date).map((x) => [x.type, x.value]));
  return {
    year: Number(p.year),
    month: Number(p.month),
    day: Number(p.day),
    hour: Number(p.hour),
    minute: Number(p.minute),
    weekday: WEEKDAYS.indexOf(p.weekday) + 1,
    key: `${p.year}-${p.month}-${p.day}`,
  };
}

/**
 * Checks and tidies a schedule sent by the app. Returns null when it is not
 * usable. Shape:
 *   { enabled, hour, minute, weekdays: [1..7], months: { "8": [15, 31], … } }
 * A month that is missing from `months` is switched off.
 */
export function normalizeSchedule(input) {
  if (!input || typeof input !== 'object') return null;
  const hour = Number(input.hour);
  const minute = Number(input.minute);
  if (!Number.isInteger(hour) || hour < 0 || hour > 23) return null;
  if (!Number.isInteger(minute) || minute < 0 || minute > 59) return null;
  if (!Array.isArray(input.weekdays)) return null;
  const weekdays = [...new Set(input.weekdays)]
    .filter((d) => Number.isInteger(d) && d >= 1 && d <= 7)
    .sort((a, b) => a - b);
  const months = {};
  if (input.months && typeof input.months === 'object' && !Array.isArray(input.months)) {
    for (const [key, range] of Object.entries(input.months)) {
      const m = Number(key);
      if (!Number.isInteger(m) || m < 1 || m > 12) continue;
      if (!Array.isArray(range) || range.length !== 2) continue;
      const from = Number(range[0]);
      const to = Number(range[1]);
      if (!Number.isInteger(from) || !Number.isInteger(to)) continue;
      if (from < 1 || to > MONTH_DAYS[m - 1] || from > to) continue;
      months[String(m)] = [from, to];
    }
  }
  return { enabled: input.enabled === true, hour, minute, weekdays, months };
}

/**
 * Should this subscriber get a reminder at `now`?
 *
 * It fires once per local day: at the chosen time or up to `windowMinutes`
 * after it (so a late or skipped cron run still delivers), only on the
 * chosen weekdays and dates, and never when the day is already logged or a
 * reminder already went out today.
 */
export function isDue(entry, now, windowMinutes = 10) {
  const s = entry && entry.schedule;
  if (!s || !s.enabled) return false;
  const p = localParts(now, entry.tz);
  if (entry.lastSent === p.key) return false;
  if (entry.loggedDate === p.key) return false;
  if (!s.weekdays.includes(p.weekday)) return false;
  const range = s.months[String(p.month)];
  if (!range || p.day < range[0] || p.day > range[1]) return false;
  const late = p.hour * 60 + p.minute - (s.hour * 60 + s.minute);
  if (late === 0) return true;
  // Catch-up for a missed run. It skips the first minute after the time
  // because the "already sent today" mark can take up to a minute to be
  // readable everywhere, and a stale read there would send it twice.
  return late >= 2 && late < windowMinutes;
}
