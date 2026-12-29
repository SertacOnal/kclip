#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
SIGN_IDENTITY=${KCLIP_SIGN_IDENTITY:--}
if [ "${KCLIP_RELEASE:-0}" = 1 ]; then
    case "$SIGN_IDENTITY" in "Developer ID Application: "*) ;; *) echo "Release requires a Developer ID Application identity." >&2; exit 1;; esac
    test -n "${KCLIP_TEAM_ID:-}" || { echo "KCLIP_TEAM_ID is required." >&2; exit 1; }
fi
swift build --build-system native -c release --product kclip
swift build --build-system native -c release --product KclipPasteService
BIN=$(swift build --build-system native -c release --show-bin-path)
APP="$PWD/dist/kclip.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/kclip" "$APP/Contents/MacOS/kclip"
SERVICE="$APP/Contents/XPCServices/kclip-paste.xpc"
mkdir -p "$SERVICE/Contents/MacOS"
cp "$BIN/KclipPasteService" "$SERVICE/Contents/MacOS/kclip-paste"
cp Resources/PasteService-Info.plist "$SERVICE/Contents/Info.plist"

cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"
python3 scripts/bundle-version.py "$APP" "$SERVICE"
if [ "$SIGN_IDENTITY" = - ]; then
    codesign --force --sign - --options runtime "$SERVICE"
    codesign --force --sign - --options runtime --entitlements Resources/App.entitlements "$APP"
    echo "Development build: ad-hoc identity; permissions may need renewal after updates."
else
    codesign --force --sign "$SIGN_IDENTITY" --timestamp --options runtime "$SERVICE"
    codesign --force --sign "$SIGN_IDENTITY" --timestamp --options runtime --entitlements Resources/App.entitlements "$APP"
fi
if [ "${KCLIP_RELEASE:-0}" = 1 ]; then
    python3 scripts/check-release-signature.py "$APP" "$KCLIP_TEAM_ID"
fi
codesign --verify --strict "$APP"
printf '\nBuilt: %s\n' "$APP"
