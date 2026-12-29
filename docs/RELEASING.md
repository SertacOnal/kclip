# Signing and release runbook

Status: publisher Developer ID signing and local notarization credentials verified; version 0.1.0 notarized, stapled and installed locally. Version 0.1.0 and the SertacOnal/tap cask are public; Homebrew installation/adoption and online audit passed. Initial packaging targets Apple Silicon only. Intel/universal support needs separate build and device testing.

## Identity and local data

One publisher identity signs the application and embedded helper. Users never need an Apple Developer account or signing certificate. Each macOS account creates a random 256-bit vault key on first use, in its local login Keychain with synchronization disabled. Reinstallation in the same account may reuse the existing key; a missing key never silently replaces the key of an existing vault. The signing key and users' vault keys are unrelated. No login password is collected or derived into a key.

Keep the bundle IDs `local.kclip` / `local.kclip.paste`, Keychain service `local.kclip.history.v1`, container location and publisher Team ID stable. Renaming them is a data migration, not a branding edit. Use the same Developer ID identity for installed test builds and public updates when validating permission persistence. Switching from today's ad-hoc build to Developer ID can require one-time Keychain and Accessibility approval. Do not reset TCC, grant all-app Keychain access or disable Gatekeeper in the installer.

Stable signing is necessary, not a guarantee of zero OS prompts. A locked Keychain, revoked permissions, certificate/team transitions or macOS privacy changes can require consent. The self-imposed sandbox profile used by the paste helper uses a deprecated Apple API; test it on each supported macOS release before shipping.

## Publisher setup (manual)

1. Enroll in the Apple Developer Program with an Apple Account using two-factor authentication. Choose Individual for personal distribution, or Organization for a qualifying legal entity (normally requires D-U-N-S). Apple currently lists USD 99/year or local pricing. The account owner must complete identity verification, legal agreements and payment.
2. Install current Xcode for convenient certificate management. In Xcode Settings > Accounts, add the account and use Manage Certificates to create **Developer ID Application**. Alternatively use the Developer portal's Certificates section with a CSR generated locally in Keychain Access. ZIP/app distribution does not need a Developer ID Installer certificate.
3. Keep the certificate's private key in the login Keychain; make a password-protected backup in secure storage. Do not put it in Git, a release ZIP or a public CI variable. Restrict signing-key access; never grant all applications unrestricted access.
4. Inspect available identities with `security find-identity -v -p codesigning`. Record the exact `Developer ID Application: ... (TEAMID)` name and 10-character Team ID. These names/IDs are not secrets.
5. Create a notarization credential profile on this Mac interactively:

```sh
xcrun notarytool store-credentials kclip-notary
```

Use your Apple ID, Team ID and an Apple app-specific password when prompted, or configure an appropriate App Store Connect API key. Do not paste credentials into chat, commit them or put passwords in shell command arguments. `notarytool`/`stapler` must be available through `xcrun`; recent Command Line Tools also include notarytool.

## Local builds with stable identity

```sh
export KCLIP_SIGN_IDENTITY='Developer ID Application: YOUR NAME (TEAMID)'
./scripts/build.sh
```

The ignored `.signing.local.json` can also hold `identity` (certificate SHA-1 fingerprint or full name), `team_id`, and `notary_profile`. Environment variables override it. A fingerprint avoids locale issues with non-ASCII certificate names; update the fingerprint when renewing the certificate. No passwords or private keys go in this file. If neither the variable nor local config supplies an identity, build.sh produces a development-only ad-hoc build and prints a warning. It does not replace `/Applications/kclip.app` automatically. Keep ad-hoc builds away from your everyday installed copy once persistent signing is configured.

## Prepare a public release

Run core and diagnostic checks first. From the repository root:

```sh
export KCLIP_SIGN_IDENTITY='Developer ID Application: YOUR NAME (TEAMID)'
export KCLIP_TEAM_ID='YOURTEAMID'
export KCLIP_VERSION='0.1.0'
export KCLIP_BUILD='1'
export KCLIP_NOTARY_PROFILE='kclip-notary'
python3 scripts/release.py
```

Replace placeholders, and increment version/build for each release. This builds the app, signs the helper then the host with hardened runtime and timestamps, checks Developer ID certificate type and team, submits a ZIP to Apple, requires Accepted status, staples and validates the ticket, checks Gatekeeper, then packages the final app. It generates `dist/releases/<version>/kclip-<version>-arm64.zip`, `SHA256SUMS`, and a real-checksum `kclip.rb`. It never publishes to GitHub or Homebrew. Rejected submissions leave no final release archive; inspect `work/notarization/receipt.json` and fetch the notary log using the submission ID and Keychain profile.

Before publishing, test a downloaded/quarantined ZIP on a clean user account: launch, encrypted recording, Enter and single-click paste into TextEdit, permission denial, lock/unlock, pause/resume, and an upgrade from a previous version signed with the same identity. Confirm no repeated permission prompts on the unchanged identity. No real cross-application paste success is implied by unit or XPC tests.

## GitHub and Homebrew

The project uses the MIT license. Inspect source history and release artifacts for credentials/private data before publishing. Publish a GitHub Release tagged `v<version>` in `SertacOnal/kclip` and attach the final ZIP and SHA256SUMS. Do not rebuild or replace files under an existing tag.

Start with an owned tap, `SertacOnal/homebrew-tap`. Copy the generated `kclip.rb` to `Casks/kclip.rb`, run `brew style` and `brew audit --cask` against the tap, and test installation from the actual public release URL. The generated Cask deliberately preserves history and Keychain data on uninstall; it does not run a destructive zap script. Users can reset their vault within kclip before uninstalling when they want their data removed.

Public installation commands:

```sh
brew tap SertacOnal/tap
brew install --cask SertacOnal/tap/kclip
brew upgrade --cask kclip
```

For updates, publish a new notarized ZIP and update the tap's version/checksum. The application does not need an updater or network access. Inclusion in Homebrew's central cask repository is a separate review, not automatic. No CI signing secrets are needed for this initial local signing workflow.

## References

- [Apple enrollment](https://developer.apple.com/help/account/membership/program-enrollment/)
- [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)
- [Notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)
- [Code identity requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/)
- [Homebrew Cask Cookbook](https://docs.brew.sh/Cask-Cookbook)

## Publishing a prepared update

After the release script completes, use a new version and build for every update. Commit the source and release notes, then tag the exact commit used for that build. For the initial release, documentation-only changes follow the unchanged notarized application sources.

```sh
git push origin main
git tag v0.1.0
git push origin v0.1.0
gh release create v0.1.0 dist/releases/0.1.0/kclip-0.1.0-arm64.zip dist/releases/0.1.0/SHA256SUMS --verify-tag --title 'kclip 0.1.0' --notes-file work/release-notes.md
```

Copy the generated `kclip.rb` into `Casks/kclip.rb` in the tap, run `brew style --cask SertacOnal/tap/kclip` and `brew audit --cask --online SertacOnal/tap/kclip`, then commit and push the tap. Users receive the new version with `brew update` followed by `brew upgrade --cask SertacOnal/tap/kclip`. Do not reuse a version or overwrite published assets. Existing matching manual installations can be registered with `brew install --cask --adopt SertacOnal/tap/kclip`.
