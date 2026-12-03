#!/bin/bash
# Installs the already-built motion-sensor service without changing the app or settings.
set -euo pipefail
cd "$(dirname "$0")/.."

LABEL=com.knockknock.knockd
HELPER=/Library/PrivilegedHelperTools/$LABEL
PLIST=/Library/LaunchDaemons/$LABEL.plist

if [[ ! -x dist/knockd ]]; then
    echo "Run ./scripts/build.sh first." >&2
    exit 1
fi
codesign --verify --strict dist/knockd
plutil -lint "support/$LABEL.plist" >/dev/null

echo "Updating the motion-sensor service. macOS needs your admin password."
# Authenticate before stopping the working service.
sudo -v
sudo install -d -m 755 -o root -g wheel /Library/PrivilegedHelperTools
sudo install -m 755 -o root -g wheel dist/knockd "$HELPER.new"
sudo launchctl bootout "system/$LABEL" 2>/dev/null || true
sudo mv -f "$HELPER.new" "$HELPER"
sudo install -m 644 -o root -g wheel "support/$LABEL.plist" "$PLIST"
sudo launchctl bootstrap system "$PLIST"
sudo launchctl print "system/$LABEL" >/dev/null
echo "Sensor service updated. KnockKnock reconnects automatically."
