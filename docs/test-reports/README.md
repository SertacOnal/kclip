# Test reports

Current tested app: **0.1.5, build 6**, source commit `8ac29754cf52a4a03afa422a652673b3dc18a743`. Tests were performed on the maintainer's Apple Silicon Mac running macOS 27.2.1. Reports distinguish live observations, source review and remaining gaps; they are not an independent security certification.

See also the [0.1.5 security-fix report](2026-12-29-security-fixes.md) for the newer packaging, signed-peer and clipboard replay regressions. The historical release table below retains its original 0.1.4 scope. For 0.1.5, all automated gates and installed integrity/permission checks passed. The owner subsequently confirmed Enter-to-paste works on the installed release, completing the manual paste check; the earlier UI automation attempt remains inconclusive. See the [verification journal](../verification.md) for the separate evidence records.

## Historical 0.1.4 results

| Area | Evidence | Scope / limitation |
| --- | --- | --- |
| Core behavior | 88 checks passed: encrypted persistence, retention/deletion, capture policy, session/error handling and recording schedules | Executable Swift test runner; not a substitute for device testing |
| Release tooling | 12 Python tests passed: publication/resume behavior and signed-feed generation | Mocked/offline regression tests plus actual publication evidence below |
| Sandbox, Keychain and XPC | Synthetic diagnostics previously passed: independent keys, persistence, isolated pasteboard, hotkey conflict preservation, helper authorization and network/vault denial | Historical diagnostic run; not rerun during the documentation-only change |
| Direct paste | Owner confirmed Return-to-paste on the signed installed build; Permissions showed Allowed after updates | Other target apps and macOS versions may behave differently |
| Release integrity | 0.1.4 notarization Accepted; nested Developer ID verification, stapled ticket and Gatekeeper assessment passed after installation | Checks the publisher identity/package acceptance, not absence of application vulnerabilities |
| Homebrew | Real upgrades to 0.1.1 and 0.1.4; cask style/online audit passed | In-app updates do not modify Homebrew receipts |
| In-app installation | Signed/notarized local test build with lower 0.1.2 metadata downloaded public 0.1.3, installed and relaunched; UI displayed 0.1.3 afterward | That lower-version test bundle was never published; not a claim that 0.1.2 was a public release |
| Current update check | 0.1.4 displayed “You're up to date” after an explicit check | No newer version was available in this run |
| Before update interaction | [Restart/network report](2026-12-29-offline-startup.md) | Sampled observation, not packet-level proof |
| After explicit update check | [Manual update/data-flow audit](2026-12-29-manual-update.md) | HTTPS payload not intercepted; tagged-source review is not a reproducible-build verification |
| Startup defaults | First-install registration code reviewed; current Settings displayed launch at login enabled | Fresh-account installation, actual logout/login and reboot were not exercised |

The [historical verification journal](../verification.md) records earlier iterations, diagnostic details, failures and corrections. Old entries about a calculator, ad-hoc signing, recording off by default, or Terminal-based updates do **not** describe the current release. The old Terminal launch conclusion was withdrawn; shipped updates use Sparkle.

The 88 core checks and 12 release-tool tests were rerun successfully while preparing these reports. Screenshots and local documentation links were also checked. No application code changed in this documentation update.

## Reproduce the automated checks

From the repository root:

```sh
./scripts/verify.sh
python3 -m unittest discover -s Tests/ReleaseTools -q
```

Optional integration diagnostics:

```sh
./scripts/diagnostics.sh
```

Diagnostics use synthetic data and a separate test Keychain item/pasteboard; macOS may request Keychain approval. They do not read or modify the general clipboard. See [the release runbook](../RELEASING.md) for signing and notarization checks.

## Coverage still needed

- Fresh macOS account: first-run login registration, permissions and Keychain prompts.
- Physical reboot/logout/login, lock/unlock, and sleep/wake on devices.
- Older supported macOS releases; Intel binaries are not distributed.
- Broader target-app paste behavior and long-running performance measurements.
- A more exhaustive privacy audit if stronger assurance than sampled networking plus source review is required.

## Documentation assets

[General](../images/settings-general.jpg), [Permissions](../images/settings-permissions.jpg), and [Updates](../images/settings-updates.jpg) are actual 0.1.4 Settings screenshots. [History search](../images/history-search.jpg) uses the current MainWindow renderer with fictional in-memory entries in an isolated preview. UI verification confirmed that searching `project` reduced six entries to three and displayed the selected entry in the preview. All screenshots were visually reviewed before publication and contain no personal clipboard entries. Public reports omit raw personal clipboard content, local account paths, private network addresses, credentials and Keychain material.
