<p align="center"><img src="Resources/AppIcon.iconset/icon_128x128@2x.png" width="112" alt="kclip icon"></p>

# kclip

Your clipboard history, a shortcut away. A lightweight, native macOS app built with Swift and AppKit: copy text, open **⌘⇧V**, search, and press **Return** to paste into your previous app.

History stays encrypted on your Mac, with a separate key for each macOS account. No account signup, cloud sync or telemetry. Update checks happen only when you click **Check for Updates…**.

[Install](#install) · [First launch](#first-launch) · [Update](#update) · [Privacy](#privacy-and-network-access) · [Test reports](docs/test-reports/README.md)

<p align="center"><img src="docs/images/history-search.jpg" width="820" alt="Clipboard history filtered by project, showing three sample results on the left and the selected launch checklist in the preview on the right"></p>

*Search on the left, full-text preview on the right. This screenshot uses the actual kclip interface with fictional, in-memory sample entries in an isolated preview. No personal clipboard history was accessed.*

## Install

Requires an **Apple Silicon Mac running macOS 13 or later**. Device testing so far covers macOS 27.2.1; older supported versions and Intel Macs have not been validated. Intel binaries are not available.

### With Homebrew

If you already use [Homebrew](https://brew.sh), run:

```sh
brew install --cask SertacOnal/tap/kclip
open /Applications/kclip.app
```

This uses the project's own public [Homebrew tap](https://github.com/SertacOnal/homebrew-tap). After installation, you can update from inside kclip—there is no need to return to Terminal each time.

### Without Homebrew

1. Open [the latest GitHub release](https://github.com/SertacOnal/kclip/releases/latest).
2. Download `kclip-<version>-arm64.zip` and unzip it.
3. Move **kclip.app** into **Applications**, then open it.
4. Follow the first-launch steps below. Subsequent updates are available inside the app.

Published builds are Developer ID signed and Apple notarized. You do not need an Apple Developer account or your own signing certificate.

## First launch

1. Open kclip from Applications or its colored menu bar icon. Open **Settings** with the gear button or **⌘,** while kclip is active.
2. In **Settings → Permissions**, check **Direct paste**. If access is missing, click **Open macOS Settings…**, enable the kclip paste component in the Accessibility settings macOS opens, then return and click **Check again**. The expected status is **Allowed — direct paste is ready**. Permission names can differ by macOS version.
3. Copy a harmless sample sentence in another app. Focus the field where you want it pasted, press **⌘⇧V**, select the entry, and press **Return**. A plain click also pastes.
4. Adjust your shortcut or startup preference in **Settings → General**. Recording and launch at login default to on for new installations. Existing startup settings are preserved; disabling launch at login will not be undone on the next launch. If macOS requires login-item approval, **Permissions → Open Login Items…** takes you there.

Clipboard history itself does not require Accessibility; direct paste does. Without that permission, selecting an entry copies it and explains that automatic paste is unavailable. If macOS asks for Keychain access, it is authorizing the local history key; kclip does not collect your Mac login password.

<p align="center"><img src="docs/images/settings-permissions.jpg" width="720" alt="Permissions settings showing direct paste allowed and launch at login enabled"></p>

## Everyday use

| Action | How |
| --- | --- |
| Open history | **⌘⇧V** or the menu bar icon |
| Find and paste text | Search, use **↑ / ↓**, then **Return**, or click an entry |
| Select several entries | **⌘-click** or **⇧-click**, then **Delete selected** |
| Clear saved history | **Delete all**, then confirm |
| Pause recording | **Recording on ▾** → 5 minutes, 30 minutes, 1 hour, or off until resumed |
| Change the shortcut | **Settings → General → Clipboard shortcut** |
| Restore the default shortcut | **Use ⌘⇧V & take over**; another app's exclusive shortcut may need releasing first |
| Set retention and exclusions | **Settings → History**; defaults are 100 entries and 7 days |
| See the installed version | **Settings → General** or **Updates** |

<p align="center"><img src="docs/images/settings-general.jpg" width="720" alt="General settings showing launch at login, recording controls, and the customizable Command-Shift-V shortcut"></p>

Source-app exclusions and sensitive clipboard markers help avoid capturing secrets but cannot recognize every secret. Pause recording when needed. Deleting saved history does not clear your current system clipboard or existing system backups.

## Update

### Easiest: inside kclip

1. Open **Settings → Updates**.
2. Click **Check for Updates…**. Merely opening this tab does not connect to the internet.
3. If a release is available, review it and choose **Install Update** to download it.
4. When ready, choose **Install and Relaunch**. Your encrypted history and local key are preserved.

If you are current, kclip shows **You’re up to date!** Automatic checks, automatic downloads and unattended updates are disabled. The update flow needs no Terminal or Homebrew command. macOS may still request authorization for a protected installation location or changed permissions.

<p align="center"><img src="docs/images/settings-updates.jpg" width="720" alt="Updates settings with installed version and the explicit Check for Updates button"></p>

### Alternative: Homebrew

```sh
brew update
brew upgrade --cask SertacOnal/tap/kclip
open /Applications/kclip.app
```

Use this route if you prefer Terminal, or have an older build whose Settings update action tries to open Terminal. In-app updating is available from 0.1.3; initialization strictly on button press is available from 0.1.4.

In-app updates replace the app but do not rewrite Homebrew's receipt, so its recorded version can lag behind **Settings → Updates**. A later Homebrew upgrade may reinstall the current release. Avoid running both update methods simultaneously.

For an **identical** manually installed copy, Homebrew can adopt it:

```sh
brew install --cask --adopt SertacOnal/tap/kclip
```

If the app differs from the current cask, adoption may refuse. Continue using in-app updates rather than forcing an overwrite.

## Privacy and network access

Each macOS account creates its own random 256-bit key in its local, non-synchronizing login Keychain. CryptoKit AES-256-GCM encrypts the saved history. The publisher's signing keys are separate from your history key. macOS may request Keychain approval; permission behavior can change if an app's signing identity changes.

From 0.1.5, replaying a history entry uses macOS’s current-device-only clipboard option and a transient marker. This limits Universal Clipboard sharing and discourages retention by cooperative clipboard managers; it does not hide text from every app on the same Mac.

The clipboard GUI has App Sandbox enabled without network entitlements. Its direct-paste helper denies network and history-container access and receives no clipboard text or vault key over XPC.

The update controller is created only after **Check for Updates…** is clicked. Launching kclip, opening Settings, or selecting Updates does not initialize it. A separate Sparkle downloader fetches the signed feed from GitHub; installation also requires your choice. System-profile sending is disabled, and kclip does not pass clipboard entries or keys to the updater. GitHub receives normal connection metadata and an app/Sparkle-version User-Agent.

Both the feed and update archive carry Sparkle signatures; the app is also Developer ID signed and notarized. Sparkle's bundled services are publisher-signed but not sandbox-restricted: this is not a guarantee that every subprocess is network-isolated. See [SECURITY.md](SECURITY.md) for the trust model and limitations, and the [manual update audit](docs/test-reports/2026-12-29-manual-update.md) for observed behavior and what the test cannot prove.

## Troubleshooting

- **Return copies but does not paste:** open **Settings → Permissions**, verify direct-paste access, then retry with the destination field focused. The user must grant macOS permissions; kclip cannot grant them itself.
- **⌘⇧V opens another app:** use the takeover button in General, release an exclusive competing shortcut, or choose a different shortcut.
- **Nothing new appears:** check recording is on, the source app is not excluded, and no save-error message is displayed. Content copied while paused is intentionally skipped.
- **Update check fails:** check connectivity and retry explicitly, or use Homebrew/the latest release ZIP. No background retry is needed to keep using local history.

## Test reports

[The test report index](docs/test-reports/README.md) separates current results from historical investigations:

- **88 core checks**, **17 release/packaging tests**, and signed XPC/replay diagnostics passed for the 0.1.5 security changes.
- [Security fix verification](docs/test-reports/2026-12-29-security-fixes.md): clean bundles, strict XPC identities and device-local replay.
- Signed/notarized installation, Homebrew upgrades and a real in-app download/install/relaunch were exercised.
- [Restart and Settings navigation](docs/test-reports/2026-12-29-offline-startup.md): no connections observed before clicking Check for Updates.
- [Manual update audit](docs/test-reports/2026-12-29-manual-update.md): GitHub/CDN traffic, empty request bodies, and a review of clipboard-to-updater data flow.

These are scoped test results, not a security certification. Separate fresh-account/reboot tests and older-macOS device coverage remain outstanding. [The historical verification journal](docs/verification.md) retains earlier failures and their corrections.

## Uninstall

For a Homebrew installation:

```sh
brew uninstall --cask SertacOnal/tap/kclip
```

For a manual installation, quit kclip and move the app from Applications to Trash. Removing the app preserves history and Keychain data. Clear history from inside kclip first if you want to remove the saved entries; this does not erase system backups or the current clipboard.

## Build and test

Install Apple's Command Line Tools, then run from the checkout:

```sh
./scripts/verify.sh
python3 -m unittest discover -s Tests/ReleaseTools -q
./scripts/build.sh
```

The output is `dist/kclip.app`. Builds are ad-hoc signed unless a signing identity is configured; keep them separate from your everyday Developer ID-signed installation. The production paste helper requires the configured Developer ID publisher; use the isolated debug diagnostics for ad-hoc helper tests.

`./scripts/security-tests.sh` runs replay and XPC identity regressions plus signed release diagnostics; it requires the configured Developer ID identity and is also run by the publisher.

`./scripts/diagnostics.sh` runs sandbox, Keychain and XPC checks with synthetic data, an independent temporary Keychain item and a named test pasteboard. It does not read or change the general clipboard. A system Keychain prompt may require manual approval.

## Publish a new version

Maintainers with signing credentials configured can publish committed changes from `main` with:

```sh
python3 scripts/publish.py 0.1.6 --build 7
```

This is the next-version example after 0.1.5/build 6, not a release already published. The command runs tests, Developer ID signing, Apple notarization, GitHub Release publication and the Homebrew tap update. Use a new version/build each time; rerun the same command to resume interrupted publication. `--check` performs preflight only. See [the release runbook](docs/RELEASING.md) for prerequisites and recovery.

## License

[MIT](LICENSE) © 2026 Sertaç Önal.
