#!/bin/bash
# Removes the knockd service and the app. Keeps your settings in
# ~/Library/Application Support/KnockKnock unless you pass --all.
set -euo pipefail

LABEL=com.knockknock.knockd
pkill -x KnockKnock 2>/dev/null || true
sudo launchctl bootout system/$LABEL 2>/dev/null || true
sudo rm -f /Library/LaunchDaemons/$LABEL.plist /Library/PrivilegedHelperTools/$LABEL /var/run/knockknock.sock
rm -rf /Applications/KnockKnock.app
if [[ "${1:-}" == "--all" ]]; then
  rm -rf "$HOME/Library/Application Support/KnockKnock"
fi
echo "KnockKnock removed."
