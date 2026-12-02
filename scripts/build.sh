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
cp "$BIN/knockd" dist/knockd

codesign --force --sign - dist/knockd
codesign --force --sign - dist/KnockKnock.app

echo "Built dist/KnockKnock.app and dist/knockd"
