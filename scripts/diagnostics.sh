#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build --build-system native --product KclipDiagnostics
BIN=$(swift build --build-system native --show-bin-path)
APP="$PWD/work/KclipDiagnostics.app"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN/KclipDiagnostics" "$APP/Contents/MacOS/kclip"
cp Resources/Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.kclip.diagnostics' "$APP/Contents/Info.plist"
codesign --force --sign - --options runtime --entitlements Resources/App.entitlements "$APP"
"$APP/Contents/MacOS/kclip"
