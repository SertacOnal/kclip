#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
SIGN_IDENTITY=${KCLIP_SIGN_IDENTITY:-$(python3 scripts/signing-config.py identity)}
SIGN_IDENTITY=${SIGN_IDENTITY:--}
KCLIP_TEAM_ID=${KCLIP_TEAM_ID:-$(python3 scripts/signing-config.py team_id)}
if [ "${KCLIP_RELEASE:-0}" = 1 ]; then
    python3 - "$SIGN_IDENTITY" <<'CHECK'
import re, sys
identity = sys.argv[1]
if not (identity.startswith("Developer ID Application: ") or re.fullmatch(r"[A-Fa-f0-9]{40}", identity)):
    sys.exit("Release requires a Developer ID Application identity or certificate fingerprint.")
CHECK
    test -n "${KCLIP_TEAM_ID:-}" || { echo "KCLIP_TEAM_ID is required." >&2; exit 1; }
fi
swift build --build-system native -c release --product kclip
swift build --build-system native -c release --product KclipPasteService
BIN=$(swift build --build-system native -c release --show-bin-path)
mkdir -p "$PWD/dist"
STAGING=$(mktemp -d "$PWD/dist/.kclip-build.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT HUP INT TERM
APP="$STAGING/kclip.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/kclip" "$APP/Contents/MacOS/kclip"
SERVICE="$APP/Contents/XPCServices/kclip-paste.xpc"
mkdir -p "$SERVICE/Contents/MacOS"
cp "$BIN/KclipPasteService" "$SERVICE/Contents/MacOS/kclip-paste"
cp Resources/PasteService-Info.plist "$SERVICE/Contents/Info.plist"

cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
mkdir -p "$APP/Contents/Frameworks"
FRAMEWORK=".build/artifacts/kclip/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
ditto "$FRAMEWORK" "$APP/Contents/Frameworks/Sparkle.framework"
cp .build/artifacts/kclip/Sparkle/LICENSE "$APP/Contents/Resources/Sparkle-LICENSE.txt"
cp Resources/Info.plist "$APP/Contents/Info.plist"
python3 scripts/bundle-version.py "$APP" "$SERVICE"
python3 scripts/bundle-staging.py validate "$APP" "$FRAMEWORK"
python3 scripts/sign-sparkle.py "$APP/Contents/Frameworks/Sparkle.framework" "$SIGN_IDENTITY"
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
python3 scripts/bundle-staging.py publish "$APP" "$PWD/dist/kclip.app"
printf '\nBuilt: %s\n' "$PWD/dist/kclip.app"
