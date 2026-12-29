<p align="center"><img src="Resources/AppIcon.iconset/icon_128x128@2x.png" width="112" alt="kclip icon"></p>

# kclip

A lightweight, native macOS clipboard history app. Search your copied text, press Return, and paste into your previous app. Built with Swift and AppKit, with no telemetry or cloud sync. Sparkle handles verified updates in a separate downloader; the clipboard app has no network-client entitlement.

## Install

Requires an **Apple Silicon Mac running macOS 13 or later**. The initial release has been tested on macOS 27.2.1; older supported versions have not yet been tested on devices. Intel binaries are not available.

```sh
brew install --cask SertacOnal/tap/kclip
open /Applications/kclip.app
```

Or download the signed, notarized ZIP from [GitHub Releases](https://github.com/SertacOnal/kclip/releases/latest) and move `kclip.app` into Applications.

For an identical manually installed copy, Homebrew can adopt it:

```sh
brew install --cask --adopt SertacOnal/tap/kclip
```

## Use

- Open history with **⌘⇧V** or the menu bar icon. Change the shortcut in **Settings → General**.
- Search, select an entry with the arrow keys, and press **Return** to paste into your previous app. A plain click also pastes; Command/Shift-click selects multiple entries.
- Enable macOS Accessibility access through **Settings → Permissions** for direct paste. Without access, the text is copied and the settings page explains what is missing.
- Recording is on by default. Pause for 5 minutes, 30 minutes, or 1 hour, or turn recording off until you resume it.
- Delete selected entries or the entire history. Defaults are 100 entries and 7 days; limits are configurable.
- Launch at login is enabled by default on first installation and can be disabled in Settings. Existing installations keep their current setting. Source-app exclusions and sensitive clipboard markers help avoid capturing secrets, but cannot detect every secret. Pause recording when needed.

## Update

```sh
brew update
brew upgrade --cask SertacOnal/tap/kclip
```

**Settings → Updates → Check for Updates…** checks the latest GitHub release inside the app. If an update is available, the update window downloads it, verifies its signature, and offers installation/relaunch. Terminal and Homebrew are not required for this flow. Checks are user-initiated; no system profile is sent.

Both the update archive and the GitHub-hosted appcast are signed with the publisher's Sparkle key, separate from each user's history key. The application also retains Developer ID signing and Apple notarization. History is preserved. macOS may still request authorization for protected installation locations or changed permissions.

Homebrew remains an alternative. In-app updates do not rewrite Homebrew's package receipt, so its recorded version may lag the app; a later `brew upgrade` reconciles the installed package. Avoid running both update methods at the same time.

```sh
brew uninstall --cask SertacOnal/tap/kclip
```

Uninstall removes the application, preserving history and Keychain data. Delete history in kclip first if you want to clear it. Deletion does not erase existing system backups or the system clipboard.

## Local, encrypted history

Each macOS account generates its own random 256-bit key in its local, non-synchronizing login Keychain. History is encrypted with CryptoKit AES-256-GCM. The publisher's signing certificate is unrelated to these per-user keys; users do not need an Apple Developer account. kclip never collects your login password.

The main app uses App Sandbox without network entitlements. The embedded direct-paste helper applies a separate fail-closed sandbox denying network access and access to the main history container. Clipboard text and keys are never passed to the helper. See [SECURITY.md](SECURITY.md) for limitations, Keychain behavior, and reporting concerns.

## Build and test

Install Apple's Command Line Tools, then:

```sh
./scripts/verify.sh
./scripts/build.sh
```

The output is `dist/kclip.app`. Builds are ad-hoc signed unless a signing identity is configured; keep these separate from your everyday Developer ID-signed installation. See [the release runbook](docs/RELEASING.md) for signing, notarization and publishing updates.

`./scripts/diagnostics.sh` runs sandbox, Keychain and XPC checks with synthetic data, an independent temporary Keychain item and a named test pasteboard. It does not read or change the general clipboard. A system Keychain prompt may require manual approval.

## Publish a new version

Maintainers with signing credentials configured can publish committed changes from `main` with:

```sh
python3 scripts/publish.py 0.1.4 --build 5
```

This runs tests, Developer ID signing, Apple notarization, GitHub Release publication and the Homebrew tap update. Use a new version/build each time; rerun the same command to resume an interrupted publication. `--check` performs preflight only. See [the release runbook](docs/RELEASING.md) for prerequisites and recovery.

## License

[MIT](LICENSE) © 2026 Sertaç Önal.

The updater is created only after you click **Settings → Updates → Check for Updates…**. Launching kclip or opening Settings (including Updates) does not start it. Automatic checks and downloads are disabled; downloading and installing require your confirmation.
