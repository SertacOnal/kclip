# Restart without an update check

**Date:** 2026-12-29 · **Build:** kclip 0.1.4 (5) · **Platform:** Apple Silicon, macOS 27.2.1

## Procedure

1. Quit the installed app normally and confirm no processes remained inside its app bundle, including the downloader left from an earlier explicit check.
2. Begin process/socket observation before relaunching the app.
3. Launch kclip, open Settings, then select Updates. Do **not** click Check for Updates.
4. Observe for 100.3 seconds overall; the relaunched app was present for approximately 95 seconds.

## Observed result

- 174 process/socket samples found only the clipboard app and its direct-paste helper. No Sparkle downloader, updater or installer appeared.
- `lsof` found no TCP/UDP sockets for those processes.
- A separate 30-sample `nettop` observation while Updates was open showed no matching connections or traffic rows and no reported tool error.
- Installed signature entitlements showed App Sandbox enabled without a network-client entitlement.
- App launch and Settings navigation remained functional; version 0.1.4/build 5, recording on and launch at login enabled were visible.

**Conclusion:** no app/helper internet connection was observed before an explicit update check. This agrees with the code path, which constructs and starts the updater only in the Check for Updates callback.

## Limits

This was an unprivileged, sampled process/socket test, not privileged packet capture or an exhaustive audit of every possible attempted connection. Sampling can miss short-lived events. macOS-owned background traffic was outside the scope. No proxy, root certificate or security settings were changed, and no clipboard contents were used as test input.

The [subsequent manual-check test](2026-12-29-manual-update.md) did observe downloader traffic with `nettop`, demonstrating that the monitoring method could see the intended update connections.
