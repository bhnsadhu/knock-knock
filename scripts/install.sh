#!/bin/bash
# Builds and installs the knockd service (asks for your password) and the app.
set -euo pipefail
cd "$(dirname "$0")/.."

LABEL=com.knockknock.knockd
HELPER=/Library/PrivilegedHelperTools/$LABEL
PLIST=/Library/LaunchDaemons/$LABEL.plist

./scripts/build.sh

echo "Installing the knockd service (needs admin rights)…"
sudo launchctl bootout system/$LABEL 2>/dev/null || true
sudo install -d -m 755 -o root -g wheel /Library/PrivilegedHelperTools
sudo install -m 755 -o root -g wheel dist/knockd "$HELPER"
sudo install -m 644 -o root -g wheel support/$LABEL.plist "$PLIST"
sudo launchctl bootstrap system "$PLIST"

echo "Installing KnockKnock.app…"
pkill -x KnockKnock 2>/dev/null || true
# Wait for the old app to exit, or `open` below lands on the dying process.
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x KnockKnock >/dev/null || break; sleep 0.3; done
rm -rf /Applications/KnockKnock.app
ditto dist/KnockKnock.app /Applications/KnockKnock.app
open /Applications/KnockKnock.app

echo "Done. Look for the hand icon in the menu bar. Service log: /var/log/knockd.log"
