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
- Data lives in the browser (shared_preferences on top of localStorage) as a
  list of `YYYY-MM-DD` strings. Backup and Restore move it between devices.
- Dark theme only. No server, no account, no location.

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
