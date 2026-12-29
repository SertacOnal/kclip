#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build --build-system native -c release --product kclip
BIN=$(swift build --build-system native -c release --show-bin-path)
APP="$PWD/dist/kclip.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/kclip" "$APP/Contents/MacOS/kclip"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign "${KCLIP_SIGN_IDENTITY:--}" --options runtime --entitlements Resources/App.entitlements "$APP"
codesign --verify --strict "$APP"
printf '\nBuilt: %s\n' "$APP"
