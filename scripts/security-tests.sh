#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
IDENTITY=${KCLIP_SIGN_IDENTITY:-$(python3 scripts/signing-config.py identity)}
[ -n "$IDENTITY" ] && [ "$IDENTITY" != - ] || { echo 'Developer ID identity required for peer identity tests.' >&2; exit 1; }
swift build --build-system native -c release --product KclipSecurityTests
BIN=$(swift build --build-system native -c release --show-bin-path)
"$BIN/KclipSecurityTests" --replay
mkdir -p work
FIXTURE=$(mktemp -d "$PWD/work/security-peers.XXXXXX")
trap 'rm -rf "$FIXTURE"' EXIT HUP INT TERM
for NAME in accepted wrong-id adhoc; do
    cp "$BIN/KclipSecurityTests" "$FIXTURE/$NAME"
done
codesign --force --sign "$IDENTITY" --timestamp --options runtime --identifier local.kclip "$FIXTURE/accepted"
codesign --force --sign "$IDENTITY" --timestamp --options runtime --identifier local.kclip.wrong-peer "$FIXTURE/wrong-id"
codesign --force --sign - --options runtime --identifier local.kclip "$FIXTURE/adhoc"
"$FIXTURE/accepted" --accept
"$FIXTURE/wrong-id"
"$FIXTURE/adhoc"
"$FIXTURE/accepted" --wrong-team

# Exercise the actual release host/helper identity checks with synthetic diagnostics.
KCLIP_DIAGNOSTICS_RELEASE=1 ./scripts/diagnostics.sh
