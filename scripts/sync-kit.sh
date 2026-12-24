#!/bin/bash
# Copies the devonshire-labs UI kit's Swift module into Sources/DevonshireKit, and its Mac App Store script
# into scripts/store.sh. --check lists differences instead.
set -euo pipefail
cd "$(dirname "$0")/.."
KIT="${DEVONSHIRE_LABS_DIR:-$HOME/Projects/devonshire-labs}"
"$KIT/kit/sync.sh" swift Sources/DevonshireKit "$@"
exec "$KIT/kit/sync.sh" store scripts/store.sh "$@"
