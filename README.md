<p align="center"><img src="Resources/AppIcon.iconset/icon_128x128@2x.png" width="112" alt="kclip icon"></p>

# kclip

A lightweight, native macOS clipboard history app. Search your copied text, press Return, and paste into your previous app. Built with Swift and AppKit, with no third-party dependencies, telemetry, cloud sync, or application network access.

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
- Launch at login is optional. Source-app exclusions and sensitive clipboard markers help avoid capturing secrets, but cannot detect every secret. Pause recording when needed.

## Update

```sh
brew update
brew upgrade --cask SertacOnal/tap/kclip
```

Settings → Updates displays the current version/build and offers **Check for Updates…** and **Update & Quit…**. These open Terminal to run Homebrew. The check prints its result there; update quits kclip and reopens it after success. Homebrew must already be installed. Errors remain visible in Terminal, and no other installed packages are upgraded.

Updates are delivered through the [project's Homebrew tap](https://github.com/SertacOnal/homebrew-tap), not an in-app updater. History and the per-user Keychain key are preserved. macOS may require permission again after a signing-identity change; ordinary releases retain the publisher and bundle identity.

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
python3 scripts/publish.py 0.1.2 --build 3
```

This runs tests, Developer ID signing, Apple notarization, GitHub Release publication and the Homebrew tap update. Use a new version/build each time; rerun the same command to resume an interrupted publication. `--check` performs preflight only. See [the release runbook](docs/RELEASING.md) for prerequisites and recovery.

## License

[MIT](LICENSE) © 2026 Sertaç Önal.
