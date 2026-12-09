# Office Days

One-tap tracker for the days you went to office. Flutter web app, live at
https://eshaananand.github.io/office-days/. Web first; the same code can
later ship as an Android or iOS app.

- **Home**: tap 👍 when you reach office, tap again to undo. Tiles show this
  week, month and quarter; "Show year" expands quarter and month totals with
  arrows to look at past years.
- **Calendar**: Monday-first month grid. Tap a past day or today to add or
  remove it. Backup copies your days to the clipboard as JSON; Restore pastes
  them back in.
- **Reminder**: the bell opens a sheet where you pick a time, the weekdays,
  and for each month either off, the whole month, or a range of dates. You
  get a quiet notification to log the day, unless you already did. See
  [Reminders](#reminders).
- Data lives in the browser (shared_preferences on top of localStorage) as a
  list of `YYYY-MM-DD` strings. Backup and Restore move it between devices.
- Dark theme only. No account, no location. Your office days never leave
  the device; the only server is the small reminder service, and it is used
  only while the reminder is switched on.
- The version and build are shown at the bottom of both tabs, and the
  Home Screen app updates itself when a newer build is published.

## Run

```bash
flutter run -d chrome
```

## Deploy to GitHub Pages

```bash
tool/deploy.sh "What changed"
```

Builds `build/web` (no service worker, versioned bootstrap JS, `404.html`
copy of the shell, base href `/office-days/`), pushes the source to `main`
and the built site to `gh-pages`. Set `BASE_HREF=/` on `tool/build_web.sh`
to build for a domain root instead.

## Reminders

The bell opens a reminder sheet: a time, the weekdays, and for each month
either off, the whole month, or a range of dates. A web app on a phone
cannot schedule its own notifications, so a small Cloudflare Worker in
`server/` does it: the app sends it the schedule, a cron trigger wakes it
every minute, and it sends a Web Push to whoever is due. `web/push_sw.js`
shows the notification.

- The worker is `office-days-reminder`, with its own KV namespace and its
  own signing keys. It shares nothing with any other worker in the account.
- It stores, per device: the push address, the schedule, the time zone, the
  last day logged and the last day reminded. Switching the reminder off
  deletes that.
- On iPhone, notifications only work from the Home Screen app (iOS 16.4+).
- Tests: `node --test server/test`
- Deploy the worker: `cd server && npx wrangler@4 deploy`
- The private signing key is the worker secret `VAPID_PRIVATE_JWK`, with a
  local copy in `server/.dev.vars` (not in git). The public key is in
  `server/wrangler.toml` and `lib/push/push_config.dart`; they must match.
