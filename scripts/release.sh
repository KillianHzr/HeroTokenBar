#!/bin/bash
# Publishes the version of VERSION: builds the app for every Mac, packs it, and makes a GitHub release of it. Installed games see
# it within six hours and update in one press. Does nothing when that version is already out.
# .github/workflows/release.yml runs it on every push to main.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(cat VERSION)"
if gh release view "v$VERSION" >/dev/null 2>&1; then echo "v$VERSION is already out."; exit 0; fi
./scripts/build-app.sh
APP="build/HeroTokenBar.app" ARCHIVE="build/HeroTokenBar.zip"
rm -f "$ARCHIVE"
ditto -c -k --keepParent "$APP" "$ARCHIVE"
"$APP/Contents/MacOS/HeroTokenBar" --notes > build/notes.md
gh release create "v$VERSION" "$ARCHIVE" --title "HeroTokenBar $VERSION" --notes-file build/notes.md --target "$(git rev-parse HEAD)"
