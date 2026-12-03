#!/bin/bash
# Copies the devonshire-labs UI kit's Swift module into Sources/DevonshireKit. --check lists differences instead.
set -euo pipefail
cd "$(dirname "$0")/.."
KIT="${DEVONSHIRE_LABS_DIR:-$HOME/Projects/devonshire-labs}"
exec "$KIT/kit/sync.sh" swift Sources/DevonshireKit "$@"
