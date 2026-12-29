# Signing and release runbook

Status: version 0.1.5/build 6 is Developer ID signed, notarized, stapled, published on GitHub and installed locally. The public SertacOnal/tap cask is updated; Homebrew installation/upgrades and online audit passed. The in-app download/install/relaunch flow was verified with the 0.1.3 release. Distribution targets Apple Silicon only; Intel/universal support needs separate build and device testing.

## One-command publication (recommended)

Commit the intended changes on `main`, then run from the kclip checkout:

```sh
python3 scripts/publish.py 0.1.6 --build 7
```

Choose a new `x.y.z` version and an increasing integer build (1–9999). The example is the next version after 0.1.5/build 6, not a release already published. Optional `--notes work/release-notes.md` uses your release notes; otherwise commit subjects since the latest release are used. Review commit subjects before publishing because they become public release notes.

This command checks the clean source tree, branch, configured repository, GitHub push permissions, local signing identity and notarization credentials. It runs the release-tool regression tests and app core tests, builds and signs, waits for Apple notarization, staples and checks Gatekeeper, pushes the exact source commit and tag, verifies uploads in a draft GitHub Release, publishes it and updates the public Homebrew Cask after style/online audit. It uses a dedicated tap clone under ignored `work/`; other local tap checkouts and the installed app are untouched. The temporary audit Cask is explicitly trusted for Homebrew 7, then untrusted and untapped when the audit ends.

Prerequisites: Apple Silicon macOS, Command Line Tools, Python 3.9+, `gh`, Homebrew 7+, a Developer ID private key/certificate in Keychain, and the existing `.signing.local.json` or equivalent environment variables. Authenticate `gh` and configure Git credentials with `gh auth setup-git` once. No new passwords, CI secrets or signing-key exports are needed. macOS can still request Keychain approval.

Read-only preflight (no build, notarization submission or publication):

```sh
python3 scripts/publish.py 0.1.6 --build 7 --check
```

### Resume and failure behavior

Rerun **the same command at the same source commit** to continue after an interruption. The version/build/source identity is recorded under `work/publish/<version>/`; notarization state and the submitted bundle are under `work/notarization/<version>/`. Final packages carry a SHA256 and source manifest in `dist/releases/<version>/`. Keep these ignored local files until publication is complete. No force-push or asset replacement is performed.

The notarization submission ID is saved before waiting (up to 60 minutes per invocation). A wait timeout does not cancel Apple's processing: rerun later. If submission succeeds but its response is lost before the ID can be saved, the tool stops instead of submitting a duplicate. Use `xcrun notarytool history --keychain-profile kclip-notary` to identify the exact version/commit-named ZIP; verify the match and recover its ID in that version's `state.json` as `submission_id`. Do not clear the journal and retry blindly. A rejected submission requires investigating Apple's log and preparing a corrected new version/build.

GitHub and Homebrew are separate services, so the update cannot be atomic across both. If the online audit or tap push fails after GitHub publication, the existing tap stays unchanged; fix the error and rerun. Already uploaded bytes are checked and reused. Missing or changed assets on an already public release cause a stop. A newer public release/tap version blocks a downgrade. The initial legacy 0.1.0 package has no new provenance manifest and is deliberately not adopted by this publisher.

The tool does not replace interactive acceptance testing: verify UI/paste behavior before committing a release, and verify actual upgrades between successive versions. To update your own installed app after publication, run `brew update` then `brew upgrade --cask SertacOnal/tap/kclip`.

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

Replace placeholders, and increment version/build for each release. This builds the app, signs the helper then the host with hardened runtime and timestamps, checks Developer ID certificate type and team, submits a ZIP to Apple, requires Accepted status, staples and validates the ticket, checks Gatekeeper, then packages the final app. It generates `dist/releases/<version>/kclip-<version>-arm64.zip`, `SHA256SUMS`, and a real-checksum `kclip.rb`. It never publishes to GitHub or Homebrew. Rejected submissions leave no final release archive; inspect `work/notarization/<version>/receipt.json` and fetch the notary log using the submission ID and Keychain profile.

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

## Sparkle / GitHub in-app updates

Sparkle 2.11.1 is pinned as a checksummed SwiftPM binary target. `build.sh` embeds and signs its nested tools before signing the host. Do not remove the downloader/installer services or broaden the GUI's network entitlement.

One-time publisher setup on a new signing Mac: `swift package resolve`, then `.build/artifacts/kclip/Sparkle/bin/generate_keys --account kclip-updates`. The key stays in login Keychain. Preserve the existing key when migrating; do not silently generate a replacement. The printed public key must match `SUPublicEDKey` in Resources/Info.plist. Never export private material into Git or a release.

The release script signs the notarized archive and generates a signed `appcast.xml` using Sparkle's tools; both signatures are verified locally. `publish.py` uploads the ZIP, SHA256SUMS and appcast together to the draft before publishing. Installed apps use `https://github.com/SertacOnal/kclip/releases/latest/download/appcast.xml`; every future latest release must include its signed appcast. The feed uses CFBundleVersion as the increasing update version and the human-readable semantic version as shortVersionString.

The unsigned-feed and Terminal-launch approaches are not used. User-triggered updates run fully inside the app, with standard Sparkle download/install/relaunch UI. Homebrew tap updates remain part of the same publication command.

## Security regression gate

The publisher runs `scripts/security-tests.sh` after core/release-tool tests. It signs synthetic peer fixtures with the configured identity, verifies real XPC acceptance/rejection, tests local-only replay on a named pasteboard, and exercises the signed release helper with separate synthetic Keychain items. No fixture is published. Production peers require the Team ID in `PastePeerIdentity`; forks must update it deliberately. Builds assemble a fresh app and check its inventory before signing.
