#!/bin/bash
# Puts this build of Focus where every copy looks for updates: the focus-latest release of the public repo
# Labern/labern.github.io. (Labern/Clean, where this code lives, is private, so nobody's Focus can read it.)
#   ./publish.sh        build, zip, upload, then read it back the way Focus does
# The app looks for "focus-v<version>" in the release's text, so that line must stay.
set -euo pipefail
cd "$(dirname "$0")"
REPO=Labern/labern.github.io
VERSION="$(tr -d '[:space:]' < VERSION)"
./build.sh --ci
rm -f Focus.zip && ditto -c -k --keepParent Focus.app Focus.zip
NOTES="focus-v$VERSION

Focus for the Mac, built $(date '+%-d %B %Y')."
if gh release view focus-latest -R "$REPO" >/dev/null 2>&1; then
  gh release upload focus-latest Focus.zip -R "$REPO" --clobber
  gh release edit focus-latest -R "$REPO" --prerelease --title "Focus (latest build)" --notes "$NOTES"
else
  gh release create focus-latest Focus.zip -R "$REPO" --prerelease --title "Focus (latest build)" --notes "$NOTES"
fi
curl -fsSL "https://github.com/$REPO/releases/download/focus-latest/Focus.zip" | cmp - Focus.zip
echo "published focus-v$VERSION: https://github.com/$REPO/releases/tag/focus-latest"
