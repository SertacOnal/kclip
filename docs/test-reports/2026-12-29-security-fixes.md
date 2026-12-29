# Security fixes for 0.1.5 / build 6

This change addresses the three prioritized findings from the local threat-model review: stale bundle contents (TM-001), paste-helper peer identity (TM-002), and device-local clipboard replay (TM-003).

## Clean packaging

`build.sh` assembles the application in a new temporary directory. Before signing, `bundle-staging.py` checks an explicit application inventory, the copied framework's inventory and symlink containment. Only a verified build replaces the previous output; a failed replacement restores it. The installed application is never used as a build destination.

Five regression tests cover stale-file removal, unexpected-resource rejection, escaping framework symlinks, symlinked output refusal and replacement failure recovery. An actual isolated rebuild also removed the harmless stale resource that had survived the old build; the resulting bundle passed deep/strict signature verification. The fixture was not installed, launched or published.

## XPC identity

Production host and helper must have the expected signing identifiers, Apple Developer ID certificate and publisher Team ID. The helper retains its parent-bundle path check, explicitly validates the host identity, and uses `NSXPCConnection.setCodeSigningRequirement` to enforce identity on the actual message sender. The GUI also constrains its helper connection. This API is available on the minimum supported macOS 13.

A real anonymous XPC probe exercised the shared production connection requirement with signed fixtures: the correct publisher/identifier was accepted; wrong identifier, ad-hoc identity and wrong expected Team ID were rejected before the exported method ran. Wrong-team testing uses a deliberately different expected Team ID against the maintainer's actual identity; it does not use a second publisher's private key. A separate signed diagnostic app additionally exercised the actual release helper, including the parent-bundle check, session callback and permission query.

The `DEBUG` helper permits only the separate `local.kclip.diagnostics` host for local diagnostics. This branch is not compiled into release builds. Production requirements do not have an ad-hoc fallback. Forks with a different publisher must deliberately change `PastePeerIdentity`; ad-hoc application builds cannot use the production direct-paste service.

## Clipboard replay

`ClipboardReplay.write` calls `prepareForNewContents(with: .currentHostOnly)` and sets the transient pasteboard marker before publishing text. Local target applications can still paste the entry. The device-local option asks macOS not to propagate this replay through Universal Clipboard; the transient marker asks cooperative clipboard managers not to retain it. Neither prevents all local applications from reading the general clipboard.

Tests verify the device-local option, publication order, failure behavior, actual text/marker roundtrip on a named test pasteboard and exclusion from capture. No general clipboard contents are read or changed by these tests. A physical two-device Handoff test has not been performed, so no such end-to-end claim is made.

## Results and release gate

- 88 core checks passed.
- 17 Python release/packaging tests passed.
- Host-only replay policy and named-pasteboard integration passed.
- Four real XPC identity scenarios passed.
- Both development and Developer ID-signed release diagnostics passed: independent synthetic Keychain keys, encrypted persistence, capture/pause behavior, session callbacks, hotkey conflict preservation, GUI network denial and paste-helper network/vault denial.
- `publish.py` now runs `security-tests.sh` before preparing a public package, so these signed-peer/replay/release-helper checks gate future releases as well.

All fixture data is synthetic. Signing keys stayed in Keychain. Actual installed-app checks after release are recorded in the verification journal. Other conditional threat-model recommendations are not claimed fixed by this release.

## Installed release outcome

0.1.5/build 6 was accepted by Apple, published to GitHub/Homebrew and installed through a 0.1.4 → 0.1.5 Homebrew upgrade. Installed integrity checks and the permissions screen passed. The separate UI automation attempt did not verify Enter-to-paste into its test target. The owner subsequently tested Enter-to-paste on the installed 0.1.5/build 6 and confirmed it works. This is user-reported manual verification, not a successful automation result. A two-device Handoff test remains outstanding. See the [verification journal](../verification.md) for exact scope.
