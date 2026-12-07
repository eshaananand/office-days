#!/usr/bin/env bash
# Release web build for GitHub Pages (project site at /office-days-flutter/).
#
# - No caching service worker, plus a kill-switch at the service-worker path
#   so a browser that ever cached an old build drops it.
# - GitHub Pages tells browsers to keep files for 10 minutes, so the
#   bootstrap and main JS are referenced with a per-build version query.
# - 404.html is a copy of the app shell so deep links and refreshes boot.
#
# Usage: tool/build_web.sh             (base href /office-days-flutter/)
#        BASE_HREF=/ tool/build_web.sh (serve from a domain root)
set -euo pipefail
cd "$(dirname "$0")/.."
BASE_HREF="${BASE_HREF:-/office-days-flutter/}"
flutter build web --release --pwa-strategy=none --base-href "$BASE_HREF"
cp web/sw_killswitch.js build/web/flutter_service_worker.js

VERSION="$(shasum build/web/main.dart.js | cut -c1-10)"
sed -i '' "s#\"mainJsPath\":\"main.dart.js\"#\"mainJsPath\":\"main.dart.js?v=${VERSION}\"#" build/web/flutter_bootstrap.js
sed -i '' "s#<script src=\"flutter_bootstrap.js\" async>#<script src=\"flutter_bootstrap.js?v=${VERSION}\" async>#" build/web/index.html
cp build/web/index.html build/web/404.html

echo "Web build ready in build/web (version ${VERSION}, base ${BASE_HREF})"
