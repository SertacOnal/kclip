<p align="center"><img src="Resources/AppIcon.iconset/icon_128x128@2x.png" width="112" alt="kclip icon"></p>

# kclip

Your clipboard history, a shortcut away. A lightweight, native macOS app: copy text, open **⌘⇧V**, search, and press **Return** to paste into your previous app.

History stays encrypted on your Mac, with a separate key for each macOS account. No account signup, cloud sync or telemetry. Update checks happen only when you click **Check for Updates…**.

[Install](#install) · [First launch](#first-launch) · [Update](#update) · [Privacy](#privacy-and-network-access)

<p align="center"><img src="docs/images/history-search.jpg" width="820" alt="Clipboard history filtered by project, showing three sample results on the left and the selected launch checklist in the preview on the right"></p>

*Search on the left, full-text preview on the right. All text shown is fictional; no personal clipboard history is included.*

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

Use this route if you prefer Terminal, or have an older build whose Settings update action tries to open Terminal.

In-app updates replace the app but do not rewrite Homebrew's receipt, so its recorded version can lag behind **Settings → Updates**. A later Homebrew upgrade may reinstall the current release. Avoid running both update methods simultaneously.

For an **identical** manually installed copy, Homebrew can adopt it:

```sh
brew install --cask --adopt SertacOnal/tap/kclip
```

If the app differs from the current cask, adoption may refuse. Continue using in-app updates rather than forcing an overwrite.

## Privacy and network access

Your saved history is encrypted on this Mac. Each macOS account has its own encryption key stored in the local login Keychain; that key is not synced to other devices. kclip does not collect your login password. macOS may occasionally ask you to approve Keychain access.

When you paste an entry from history, kclip asks macOS to keep it on the current device and asks compatible clipboard managers not to save it again. Other apps on the same Mac may still be able to read the system clipboard.

kclip does not start update connections when you launch it, open Settings or select Updates. Only **Check for Updates…** starts a check with GitHub. Downloading and installing also require your choice. Your clipboard entries and history key are not passed to the updater; GitHub receives ordinary connection information, such as your IP address and application version.

Updates are signed and verified, and published apps are Apple notarized. A separate updater has network and installation access, so these protections are not a guarantee against every security risk. See [security and privacy details](SECURITY.md) for limitations and how to report a concern.

## Troubleshooting

- **Return copies but does not paste:** open **Settings → Permissions**, verify direct-paste access, then retry with the destination field focused. The user must grant macOS permissions; kclip cannot grant them itself.
- **⌘⇧V opens another app:** use the takeover button in General, release an exclusive competing shortcut, or choose a different shortcut.
- **Nothing new appears:** check recording is on, the source app is not excluded, and no save-error message is displayed. Content copied while paused is intentionally skipped.
- **Update check fails:** check connectivity and retry explicitly, or use Homebrew/the latest release ZIP. No background retry is needed to keep using local history.

## Uninstall

For a Homebrew installation:

```sh
brew uninstall --cask SertacOnal/tap/kclip
```

For a manual installation, quit kclip and move the app from Applications to Trash. Removing the app preserves history and Keychain data. Clear history from inside kclip first if you want to remove the saved entries; this does not erase system backups or the current clipboard.

## License

[MIT](LICENSE) © 2026 Sertaç Önal.
