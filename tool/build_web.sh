#!/usr/bin/env bash
# Release web build for GitHub Pages (project site at /office-days/).
#
# - No caching service worker, plus a kill-switch at the service-worker path
#   so a browser that ever cached an old build drops it.
# - GitHub Pages tells browsers to keep files for 10 minutes, so the
#   bootstrap and main JS are referenced with a per-build version query.
# - 404.html is a copy of the app shell so deep links and refreshes boot.
#
# Usage: tool/build_web.sh             (base href /office-days/)
#        BASE_HREF=/ tool/build_web.sh (serve from a domain root)
set -euo pipefail
cd "$(dirname "$0")/.."
BASE_HREF="${BASE_HREF:-/office-days/}"

# The version comes from pubspec.yaml (the part before "+"); the build id is
# the build time. Both are shown in the app, and the build id is also what
# the auto-update check in web/index.html compares against build.json.
APP_VERSION="$(grep '^version:' pubspec.yaml | sed 's/version: *//; s/+.*//')"
BUILD_ID="$(date +%Y%m%d.%H%M)"

flutter build web --release --pwa-strategy=none --base-href "$BASE_HREF" \
  --dart-define=APP_VERSION="$APP_VERSION" --dart-define=BUILD_ID="$BUILD_ID"
cp web/sw_killswitch.js build/web/flutter_service_worker.js
printf '{"version":"%s","build":"%s"}\n' "$APP_VERSION" "$BUILD_ID" > build/web/build.json
sed -i '' "s#__BUILD_ID__#${BUILD_ID}#" build/web/index.html

VERSION="$(shasum build/web/main.dart.js | cut -c1-10)"
sed -i '' "s#\"mainJsPath\":\"main.dart.js\"#\"mainJsPath\":\"main.dart.js?v=${VERSION}\"#" build/web/flutter_bootstrap.js
sed -i '' "s#<script src=\"flutter_bootstrap.js\" async>#<script src=\"flutter_bootstrap.js?v=${VERSION}\" async>#" build/web/index.html
cp build/web/index.html build/web/404.html

echo "Web build ready in build/web (v${APP_VERSION} build ${BUILD_ID}, js ${VERSION}, base ${BASE_HREF})"
