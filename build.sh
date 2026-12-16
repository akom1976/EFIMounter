#!/bin/bash
# Builds EFI Mounter and creates "EFI Mounter.app".
# Usage:  ./build.sh            -> creates the app in ./build
#         ./build.sh --install  -> also copies it to /Applications
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="EFI Mounter"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"

echo "▸ Building (release)…"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "▸ Creating app bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/EFIMounter" "$APP/Contents/MacOS/EFIMounter"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Ad-hoc code signing…"
codesign --force --sign - "$APP"

if [[ "${1:-}" == "--install" ]]; then
    echo "▸ Installing to /Applications…"
    pkill -x EFIMounter 2>/dev/null || true
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP" /Applications/
    open "/Applications/$APP_NAME.app"
fi

echo "✓ Done: $APP"
