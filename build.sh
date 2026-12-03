#!/bin/bash
# Builds Doorstop.app into ./build
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Doorstop"

APP="build/Doorstop.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Doorstop"
# Sparkle: the framework goes in Frameworks/ (without its XPC services, which a non-sandboxed app doesn't use).
mkdir -p "$APP/Contents/Frameworks"
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
ditto "$(swift build -c release --show-bin-path)/Sparkle.framework" "$SPARKLE"
rm -rf "$SPARKLE/Versions/B/XPCServices" "$SPARKLE/XPCServices"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Doorstop"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# The updater compares CFBundleVersion, so it's the git commit count: a plain integer that only grows.
VERSION="$(cat VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD)"
/usr/libexec/PlistBuddy \
    -c "Set :CFBundleShortVersionString $VERSION" \
    -c "Set :CFBundleVersion $BUILD_NUMBER" \
    "$APP/Contents/Info.plist"

# Ad-hoc sign so macOS will run it locally: the framework first, then the app.
codesign --force --sign - "$SPARKLE"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"

echo "Built $APP ($VERSION, build $BUILD_NUMBER)"
echo "Run with: open \"$APP\"  (or copy it to /Applications)"
