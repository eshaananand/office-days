# Office Days (Flutter)

One-tap tracker for the days you went to office, rebuilt in Flutter from the
[static HTML version](https://eshaananand.github.io/office-days/). Web first;
the same code can later ship as an Android or iOS app.

- **Home**: tap 👍 when you reach office, tap again to undo. Tiles show this
  week, month and quarter; "Show year" expands quarter and month totals with
  arrows to look at past years.
- **Calendar**: Monday-first month grid. Tap a past day or today to add or
  remove it. Backup copies your days to the clipboard as JSON; Restore pastes
  them back in.
- Data lives in the browser (shared_preferences on top of localStorage) as a
  list of `YYYY-MM-DD` strings, the same shape as the HTML app, so a backup
  from one restores into the other.
- Follows the system light/dark theme. No server, no account, no location.

## Run

```bash
flutter run -d chrome
```

## Build for GitHub Pages

```bash
tool/build_web.sh
```

Produces `build/web` with no service worker, versioned bootstrap JS and a
`404.html` copy of the shell, with base href `/office-days-flutter/`.
Set `BASE_HREF=/` to serve from a domain root.
