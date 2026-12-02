#!/bin/bash
# Builds dist/KnockKnock.app and dist/knockd (release, ad-hoc signed).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)"

rm -rf dist
mkdir -p dist/KnockKnock.app/Contents/MacOS
cp "$BIN/KnockKnock" dist/KnockKnock.app/Contents/MacOS/
cp support/Info.plist dist/KnockKnock.app/Contents/
mkdir -p dist/KnockKnock.app/Contents/Resources
cp support/AppIcon.icns dist/KnockKnock.app/Contents/Resources/
cp "$BIN/knockd" dist/knockd

# Sign with an Apple Development certificate when there is one, so macOS
# keeps the Accessibility permission across rebuilds. Otherwise sign ad hoc,
# which works but asks for the permission again after every rebuild.
IDENTITY="${KNOCK_SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/{print $2; exit}')}"
IDENTITY="${IDENTITY:--}"
codesign --force --sign "$IDENTITY" dist/knockd
codesign --force --sign "$IDENTITY" dist/KnockKnock.app
[[ "$IDENTITY" == "-" ]] && echo "Signed ad hoc" || echo "Signed with $IDENTITY"

echo "Built dist/KnockKnock.app and dist/knockd"
