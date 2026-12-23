#!/bin/bash
#
# Publishes the committed code: builds the app, hands it to the devonshire-labs publish kit
# (disk image + Sparkle appcast on releases.devonshirelabs.io, beta channel), then tags the commit.
#
#   scripts/release.sh                     notes are the commit titles since the last release
#   scripts/release.sh "What changed."
#
# Handoff's after-merge step runs this in its _release checkout of main. The build number is the
# git commit count: commit before releasing again. Raise VERSION for a new version number.
# Needs the devonshire-labs repo (DEVONSHIRE_LABS_DIR, default ~/Projects/devonshire-labs) with
# its R2 credentials and Sparkle tools set up.

set -euo pipefail
cd "$(dirname "$0")/.."

KIT="${DEVONSHIRE_LABS_DIR:-$HOME/Projects/devonshire-labs}"

if [ -n "$(git status --porcelain)" ]; then
    echo "Commit or stash your changes first: a release is built from the committed code." >&2
    exit 1
fi

if ! scripts/sync-kit.sh --check >&2; then
    echo "Sources/DevonshireKit doesn't match the kit in $KIT. Bring that checkout up to date, run scripts/sync-kit.sh and commit the copy." >&2
    exit 1
fi

VERSION="$(cat VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD)"
TAG="v$VERSION-$BUILD_NUMBER"
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    echo "Release $TAG already exists. Commit something new first." >&2
    exit 1
fi

NOTES="${1:-}"
if [ -z "$NOTES" ]; then
    PREVIOUS="$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null || true)"
    NOTES="$(git log --format='- %s' ${PREVIOUS:+$PREVIOUS..}HEAD)"
fi

./build.sh

# No --dmg: the kit builds a plain one, which is all an update needs.
node "$KIT/release/publish.js" doorstop --app build/Doorstop.app --notes "$NOTES"

echo "==> Tagging $TAG"
git tag "$TAG"
git push origin "$TAG"
echo "==> Released $TAG"
