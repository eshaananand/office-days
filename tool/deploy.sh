#!/usr/bin/env bash
# One-shot release: build the web app, commit and push the source to main,
# and publish build/web to the gh-pages branch that GitHub Pages serves.
#
#   ./tool/deploy.sh "Short message describing the change"
#
# Re-running is harmless: steps with nothing to commit are skipped.
set -euo pipefail

cd "$(dirname "$0")/.."
MSG="${1:-Update Office Days}"
REMOTE="$(git remote get-url origin)"

echo "==> Building"
./tool/build_web.sh

echo "==> Committing source"
git add -A
if git diff --cached --quiet; then
  echo "    nothing new in source"
else
  git commit -q -m "$MSG"
  git log --oneline -1
fi
git push origin main

echo "==> Publishing site to gh-pages"
(
  cd build/web
  rm -rf .git
  touch .nojekyll
  git init -q -b gh-pages
  git add -A
  git -c user.name="$(git -C ../.. config user.name)" \
      -c user.email="$(git -C ../.. config user.email)" \
      commit -q -m "Deploy: $MSG"
  git push -q --force "$REMOTE" gh-pages:gh-pages
  rm -rf .git
)

VERSION="$(grep -o 'flutter_bootstrap.js?v=[0-9a-f]*' build/web/index.html | cut -d= -f2)"
echo "==> Done. Live within ~2 minutes at https://eshaananand.github.io/office-days-flutter/ (build $VERSION)"
