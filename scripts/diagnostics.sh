#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CONFIG=debug
IDENTITY=-
BUNDLE_ID=local.kclip.diagnostics
APP="$PWD/work/KclipDiagnostics.app"
if [ "${KCLIP_DIAGNOSTICS_RELEASE:-0}" = 1 ]; then
    CONFIG=release
    IDENTITY=${KCLIP_SIGN_IDENTITY:-$(python3 scripts/signing-config.py identity)}
    [ -n "$IDENTITY" ] && [ "$IDENTITY" != - ] || { echo "Signed diagnostics require Developer ID." >&2; exit 1; }
    BUNDLE_ID=local.kclip
    APP="$PWD/work/KclipSignedDiagnostics.app"
fi
swift build --build-system native -c "$CONFIG" --product KclipDiagnostics
swift build --build-system native -c "$CONFIG" --product KclipPasteService
BIN=$(swift build --build-system native -c "$CONFIG" --show-bin-path)
mkdir -p "$APP/Contents/MacOS"
cp "$BIN/KclipDiagnostics" "$APP/Contents/MacOS/kclip"
cp Resources/Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$APP/Contents/Info.plist"
SERVICE="$APP/Contents/XPCServices/kclip-paste.xpc"
mkdir -p "$SERVICE/Contents/MacOS"
cp "$BIN/KclipPasteService" "$SERVICE/Contents/MacOS/kclip-paste"
cp Resources/PasteService-Info.plist "$SERVICE/Contents/Info.plist"
codesign --force --sign "$IDENTITY" --options runtime "$SERVICE"
"$SERVICE/Contents/MacOS/kclip-paste" --self-test-network
codesign --force --sign "$IDENTITY" --options runtime --entitlements Resources/App.entitlements "$APP"
"$APP/Contents/MacOS/kclip"
