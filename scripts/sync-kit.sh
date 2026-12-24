#!/bin/bash
# Copies the devonshire-labs UI kit's Swift module into Sources/DevonshireKit, and its Mac App Store script
# into scripts/store.sh. --check lists differences instead.
set -euo pipefail
cd "$(dirname "$0")/.."
KIT="${DEVONSHIRE_LABS_DIR:-$HOME/Projects/devonshire-labs}"
# Both run, so --check lists everything that differs.
status=0
"$KIT/kit/sync.sh" swift Sources/DevonshireKit "$@" || status=$?
"$KIT/kit/sync.sh" store scripts/store.sh "$@" || status=$?
exit "$status"
