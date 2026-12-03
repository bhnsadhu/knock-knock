#!/bin/bash
# Builds and installs the knockd service (asks for your password) and the app.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build.sh
./scripts/install-service.sh

echo "Installing KnockKnock.app…"
pkill -x KnockKnock 2>/dev/null || true
# Wait for the old app to exit, or `open` below lands on the dying process.
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x KnockKnock >/dev/null || break; sleep 0.3; done
rm -rf /Applications/KnockKnock.app
ditto dist/KnockKnock.app /Applications/KnockKnock.app
open /Applications/KnockKnock.app

echo "Done. Look for the hand icon in the menu bar. Service log: /var/log/knockd.log"
