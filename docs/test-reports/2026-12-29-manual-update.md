# Explicit update check and clipboard data-flow audit

**Date:** 2026-12-29 · **Build:** kclip 0.1.4 (5) · **Platform:** Apple Silicon, macOS 27.2.1

## Procedure

Start filtered process/network observation, then click **Settings → Updates → Check for Updates…** in the installed signed app. Inspect the UI outcome and macOS CFNetwork logs. Review the application's updater integration and the matching official Sparkle source tag. No installation was requested.

Observation lasted **60.2 seconds**, with **336 process samples** and **55 one-second nettop samples**. The UI returned “kclip 0.1.4 is currently the newest version available.”

## Network evidence

| Observation | Result |
| --- | --- |
| Process carrying traffic | Bundled Sparkle `Downloader`; no GUI/paste-helper traffic appeared |
| Remote destinations | TCP/443 at `140.82.121.3` and `185.199.111.133` |
| DNS correlation during test | Addresses matched `github.com` and `release-assets.githubusercontent.com`, respectively |
| Request sequence | One CFNetwork task: two HTTP 302 redirects, followed by HTTP 200 |
| Request bodies | All three transmissions logged `sent request, body N 0` |
| Network counters | 22,800 bytes received; 6,796 bytes sent; counters stopped increasing after completion |
| Cleanup | CFNetwork logged both connections cleaned up |

Counters include protocol overhead; they are not clipboard payload measurements. Hostname attribution combines live DNS correlation with the configured GitHub feed and redirect behavior; encrypted URLs were not directly captured. `lsof` sampling missed the brief connections, so connection conclusions rely on `nettop` and CFNetwork instead.

## Source and data-flow review

The app integration in [AppDelegate.swift](../../Sources/KclipApp/AppDelegate.swift) creates the updater only in the explicit Settings callback. Both delegates are nil. Automatic checks, automatic downloads and system-profile sending are disabled before startup.

The application passes no clipboard text, history repository, vault key, custom HTTP headers or custom feed parameters to Sparkle. The configured feed is the GitHub release appcast in [Info.plist](../../Resources/Info.plist).

Reviewed official Sparkle **2.11.1**, commit `7653e0fd5fedeac1951de8059ca891396f8b808c`:

- [SPUUpdater.m](https://github.com/sparkle-project/Sparkle/blob/7653e0fd5fedeac1951de8059ca891396f8b808c/Sparkle/SPUUpdater.m): with no delegate and system-profile sending off, no custom feed query parameters are added.
- [SUAppcastDriver.m](https://github.com/sparkle-project/Sparkle/blob/7653e0fd5fedeac1951de8059ca891396f8b808c/Sparkle/SUAppcastDriver.m) and [SPUDownloadDriver.m](https://github.com/sparkle-project/Sparkle/blob/7653e0fd5fedeac1951de8059ca891396f8b808c/Sparkle/SPUDownloadDriver.m): create a default GET request and add Accept/User-Agent headers.
- [SPUUserAgent+Private.m](https://github.com/sparkle-project/Sparkle/blob/7653e0fd5fedeac1951de8059ca891396f8b808c/Sparkle/SPUUserAgent%2BPrivate.m): builds the User-Agent from the application name/version and Sparkle version.
- [SPUDownloader.m](https://github.com/sparkle-project/Sparkle/blob/7653e0fd5fedeac1951de8059ca891396f8b808c/Downloader/SPUDownloader.m) and its protocol: the downloader receives the URL request, not clipboard/history/key objects.

A search of the reviewed Sparkle and Downloader directories found no pasteboard or kclip history-key access. This supports the reviewed data flow; a text search alone is not a complete security analysis.

## Conclusion and limits

Observed traffic is consistent with fetching the signed update feed through GitHub and its asset CDN. No clipboard-history transmission was found, and the application integration has no identified path passing history to the updater.

This is **not an absolute proof of absence**:

- HTTPS headers, URLs and payload were not decrypted or intercepted. Empty request bodies alone cannot exclude data in headers/URLs; source review addresses that separately.
- Reviewing the official source tag does not establish a reproducible-build proof for the prebuilt framework.
- Sampled monitoring can miss short-lived events.
- Bundled Sparkle services are publisher-signed but not sandbox-restricted; isolation is not an absolute capability guarantee.
- Normal requests expose IP/network metadata and the app/Sparkle-version User-Agent to GitHub.

No clipboard contents were copied into network tools, test requests or this report. No proxy, root certificate, credentials or security settings were changed. See [SECURITY.md](../../SECURITY.md) for the wider trust model.
