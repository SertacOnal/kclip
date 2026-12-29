# Doğrulama — 29 Aralık 2026

> Historical journal: entries describe the state at their original time, including superseded behavior and failed approaches. For the current tested release and limitations, start with the [test report index](test-reports/README.md).

Ortam: Apple Silicon, macOS 27.2.1, Swift 6.4.2 Command Line Tools. Tam Xcode/XCTest ve Apple code-signing identity kurulu değil.

- Çekirdek: 74 bağımsız kontrol geçti. Hesaplama, limitler, seçimli silme, şifreli dosya, yanlış anahtar/kurcalama, eksik anahtar, güvenli olmayan yol ve hata sırasında orijinal dosyanın korunması.
- Ayrı sandbox diagnostic uygulaması: login Keychain anahtar oluşturma/yeniden okuma, sentetik kasa roundtrip, özel isimli pano ile yakalama ve hassas işaret/duraklatma, gerçek hotkey çakışmasında eski kayıt korunması, ağ bağlantısının EPERM/EACCES ile reddi — geçti.
- Keychain diagnostic öğeleri ve sentetik dosyalar test sonunda kaldırılır. Genel sistem panosu testte okunmaz veya değiştirilmez.
- Gerçek AppKit UI: ilk açılışta izleme kapalı, arama/hesap kutusunda `125*1,20 → 150`, Ayarlar, kısayol kaydı başlangıcı ve Escape ile iptal — gözlendi.
- İmza/entitlement: ad-hoc hardened runtime, App Sandbox true; network.client ve network.server yok. `codesign --verify --strict` geçti.
- İlk release paketinin diskteki boyutu: yaklaşık 424 KiB. İki pencere açıkken ölçülen RSS yaklaşık 118 MiB, anlık CPU %0.0. Bu bir örnek ölçüm; uzun süreli performans ölçümü değildir.

## Henüz fiziksel oturumda denenmeyenler

Kullanıcı oturumunu kesmemek için gerçek ekran kilidi, uyku/uyanma ve logout/login testleri yapılmadı. Otomatik başlatma ayarı varsayılan kapalı bırakıldı. Kullanıcıya ait gerçek pano geçmişiyle çalışma testi yapılmadı; sentetik testler kullanıldı. Uygulama güncellemesi sonrası Keychain izin davranışı ayrıca kullanıcı tarafından doğrulanmalı.

## Kararlar

Kullanıcı bu Mac’te uygun Apple imzası olmadığı için klasik login Keychain kullanımını açıkça onayladı. Data Protection Keychain’in cihaz bağı özellikleri vaat edilmiyor. XCTest eksikliğinde dış paket yüklemek yerine Swift executable test runner kullanıldı. SwiftPM native build engine şu toolchain’de deprecation uyarısı verir; build/test başarılıdır. Klasik Keychain ACL API’leri Apple tarafından legacy/deprecated olarak işaretlidir; tercih edilen yerel backend için bilinçli kullanımdır.

## Bağımsız inceleme sonrası

Salt okunur bağımsız inceleme üç önemli bulgu verdi. Bildirim gelmeden oturum kaybı ve gerçek disk yazma hatasının başarılı okumayla gizlenmesi için önce başarısız olan regresyonlar eklendi (74 kontrol içinde 6 hata), ardından düzeltildi (74/74). Session guard izleme kapalıyken de görünür kayıtları temizliyor; başarısız yazım uyarısı açık yeniden deneme ve başarılı yazım olmadan kalkmıyor. Standart uygulama/düzen/pencere menüsü eklendi; Command-W’nin ilk sürümde işlemediği canlı UI’da gözlendi. Son UI doğrulaması aşağıda kaydedilecek.

Ek düzeltmeler: Enter yalnızca arama/tablo gezinmesinde kopyalama yapar; ayarlar kayıt temizleme hatasını başarı gibi göstermez. Bu Mac’in varsayılan klasik Keychain yolu `security default-keychain -d user` ile login.keychain-db olarak doğrulandı. Farklı default Keychain kullanan makinelerde seçilen depo değişebilir; bu ortam değişikliği burada test edilmedi.

Son kurulu sürümde hesaplama (`125*1,20 = 150`, `(12+8)/4 = 5`), Command-A ile arama metnini değiştirme, Command-W ile Ayarlar penceresini kapatma ve Command-Q ile çıkış doğrulandı. Carbon kısayol kaydı ve çakışma testleri geçti; otomasyonla başka uygulamadan gönderilen Option-Space pencere açılışı gözlenemedi (native otomasyon pencere hedefi zaman aşımına uğradı). Fiziksel global kısayol tetikleme kullanıcı tarafından ayrıca denenmeli; menü çubuğu ve uygulamayı yeniden açma alternatifleri vardır.

## 2026-12-29 — Command palette and brand refresh

- Dark native AppKit command palette with search, rounded violet selection, full-text preview, record count and keyboard hints; matching settings appearance.
- Original cyan/violet/pink vector K mark, non-template colored status item (orange failure badge retained), and bundled multi-resolution `.icns` app icon. Regenerate with `scripts/generate-icons.sh`.
- Reference for the list/detail interaction: https://www.raycast.com/core-features/clipboard-history . No Raycast artwork or code is included.
- Release build and strict installed-app signature verification passed. Existing core suite: 74 checks, zero failures.
- Native UI inspection verified empty state, calculator result `(125 + 75) * 1.20 = 240`, settings, selected-row navigation and full-width text preview. Populated-history inspection used a separate temporary app with synthetic records; real clipboard monitoring remained off. Preview process stopped afterward.
- Privacy closure now clears the preview text and metadata as well as the existing search/list fields.

## 2026-12-29 — English interface

- Translated all app-owned interface text, menus, accessibility labels, permission descriptions, confirmation dialogs and error messages to English. New Keychain item display labels are English; service/account identifiers are unchanged.
- Declared English as the bundle language and explicitly use English date labels. Calculator example uses a decimal point; both supported decimal input styles remain available.
- 74 core checks passed. Release build and strict installed-app signature verification passed. Inspected installed main window and settings to confirm English text and layout.

## 2026-12-29 — Settings panel refresh

- Used the user's open Raycast Settings window as a visual reference: icon navigation, aligned settings rows and generous section spacing.
- Reorganized the existing settings into General, History and Privacy tabs with rounded cards, an original brand banner, a prominent shortcut recorder and separate vault recovery controls. Interface remains English.
- Tab changes cancel an active shortcut recording without changing the saved shortcut. History edits remain in the existing controls until explicitly saved; startup and shortcut actions retain their existing behavior.
- Inspected all three tabs in the installed app, verified shortcut capture cancellation on tab changes, and checked the final 840×640 content layout. No history or privacy settings were changed during verification.
- Release build, strict installed-app signature verification and 74 core checks passed.

## 2026-12-29 — Clipboard-only shortcut takeover

- Removed Calculator.swift, calculator-only tests, calculation UI and calculator copy. Search now filters clipboard history only.
- Default shortcut is Command-Shift-V. A versioned one-time preference migration applies it on this upgrade, saving only after successful registration. Later custom shortcuts remain persisted.
- All registrations now use Carbon `kEventHotKeyExclusive`: shared registrants are suppressed while kclip owns the shortcut. Another exclusive owner can still block registration; failure keeps the existing registration and reports the conflict. No Accessibility, event tap, Apple Events, network permission or sandbox change was introduced.
- Settings → General includes “Use ⌘⇧V & take over”. Native UI verified changing to Control-Option-J, clicking the button to return to Command-Shift-V, and persistence across restart. Re-registering the same key with a different label is now idempotent. Recording the currently active shortcut is handled by the existing hotkey callback.
- Raycast Clipboard History was observed using Command-Shift-V. It was briefly disabled during investigation and restored to enabled. Exclusive Command-Shift-V registration succeeded with Raycast's assignment enabled; final application also registered successfully. Raycast configuration is not altered by the takeover button.
- Toggle checks whether the main window is key, rather than merely visible, so a window behind another application is brought forward.
- 56 remaining core checks passed (calculator cases removed, Command-Shift-V policy case added). Diagnostics passed, including default key mapping, same-key relabeling, conflict preservation, encrypted persistence, isolated clipboard capture and network sandbox denial. Release build and strict installed-app signature verification passed.
- CUA-generated Command-Shift-V did not produce an observable foreground change; physical-key invocation remains unverified by automation. Registration and settings actions were verified independently.

## 2026-12-29 — Recording on by default and timed pauses

- Per user request, recording defaults on with a one-time migration from the former opt-in default. Later manual-off choices persist across relaunch.
- Recording controls in the tray, main window and General settings offer Resume, 5 minutes, 30 minutes, 1 hour, and off until manually resumed. Persisted absolute deadlines survive restart; a deadline timer, clipboard poll and wake handling reconcile expiry.
- Resume resets the clipboard change counter to skip content copied during the pause. Automatic expiry preserves session locks and sticky save failures. Explicit Resume can retry a blocked vault operation.
- 88 core checks passed, including all pause durations, exact expiry boundaries, restart persistence, manual-off precedence, early resume, and locked/error states. Sandboxed diagnostics passed, including an isolated named-pasteboard pause/resume boundary test with synthetic data.
- Native UI verified Recording on after upgrade, menu options, Pause for 5 minutes, manual off, and Resume. Final observed state: Recording on. Existing launch-at-login setting remained enabled. No real clipboard content was requested for verification.
- Release build and strict installed-app signature verification passed.

## 2026-12-29 — Direct paste (Accessibility setup pending)

- Enter and plain single click now request paste into the application remembered before opening kclip. Command/Shift click retains multi-selection. Synthetic UI harness verified Enter, one plain click, and no action for Command-click; no real clipboard content was used in the harness.
- Added an embedded XPC paste helper. Main app remains App Sandbox enabled. Helper uses a mandatory fail-closed Seatbelt profile denying network and production vault-container read/write; diagnostic socket and open checks both returned permission denial. The profile uses deprecated sandbox_init and must be retested on future macOS releases.
- Authenticated XPC connection from sandboxed diagnostics succeeded. Invalid paste requests failed closed. Existing 88 core checks and all diagnostics passed.
- Helper requires Accessibility, checks session availability, target identity/frontmost app, clipboard change count and released modifiers, then sends only Cmd-V. It never receives clipboard text over XPC. Cancellation and timeout prevent pending work; clipboard-only fallback explains missing permission.
- Installed release and nested signatures verified. No real cross-application paste is claimed verified yet: user Accessibility authorization and an end-to-end synthetic document test remain pending.

## Permissions settings and repeated prompt handling

- Added Permissions tab with live helper access check, optional SMAppService startup state, contextual instructions, explicit settings links and Check again. Checks run on window activation and tab selection without requesting permission.
- Permission queries have a five-second timeout and deliver their result only once; stale UI replies are ignored.
- Missing access now opens the permissions page with a copied-text notice, rather than a repeated modal alert. Native permission prompting is limited to the first explicit setup request per launch.
- 88 core checks passed; release build and sandbox/XPC diagnostics passed. Installed Permissions UI displayed missing direct-paste access and enabled login startup; settings button opened Device Control and Data Access. The OS toggle was on while the helper check was false. Installed code requirement is cdhash-bound (ad-hoc), consistent with permission invalidation after updates. Actual direct paste remains unverified.

## XPC session validation correction

- User observed a permission error despite a successful permission check. TCC logs showed Accessibility/PostEvent allowed; a synthetic XPC probe reproduced the helper's CGSession-based session check returning false, even after AppKit initialization. The combined guard incorrectly reported this as missing Accessibility permission.
- The authenticated parent now exports a session-validation callback. The helper requests fresh confirmation before activation and immediately before posting. The app requires a pending paste and an available unlocked session; lock/cancel invalidates the request. Missing replies fail closed after 500 ms. Final focus, clipboard, modifier and permission checks still run immediately before sending.
- Regression diagnostics verified active-session acceptance through the callback (with an invalid target rejected before any action), locked-session rejection and missing-reply timeout. Sandbox network/vault denial, encrypted persistence, clipboard isolation and hotkey diagnostics passed; core suite 88/88. Actual interactive paste still needs verification after renewing the updated local build's permission.

## Resume encrypted kclip / simplify paste ownership

- Kept the AES-GCM vault, login Keychain and sandboxed history app. No Spotlight history integration or new dependencies.
- Moved destination activation and bounded modifier/focus waiting to DirectPaste in the GUI app. The helper no longer owns an activation loop or consults a GUI session dictionary; it obtains one fresh host authorization and sends only Cmd-V after final target/focus/clipboard/modifier/permission checks.
- Regression diagnostics passed (active/locked/missing session callbacks, XPC caller authentication, sandbox network/vault denial, encrypted persistence, clipboard isolation, timed pause, hotkey conflict). Core tests: 88 checks, zero failures. Release and strict nested signature verification passed.
- Installed update; reset only local.kclip Accessibility registration to avoid the previously demonstrated stale cdhash match. Interactive Enter/click paste acceptance remains pending renewal of macOS permission. Launch at login remains at the user's last setting (off).

## Publisher-signed release preparation

- Kept per-account random non-synchronizing login Keychain keys and stable existing bundle/service/container identities. Added diagnostic coverage proving independently created vault identities receive distinct keys.
- Build script accepts a persistent signing identity, timestamps certificate-signed bundles and distinguishes ad-hoc development from release mode. Validated version/build numbers are applied to app and helper.
- Release tooling checks Developer ID certificate OID, Apple anchor, Team ID, hardened runtime and timestamp; requires notarization Accepted, stapling and Gatekeeper assessment before final ZIP/checksum/Cask generation. Initial release architecture is arm64. No publication/automatic installation or credential creation performed.
- Release build and 88 core checks passed; encrypted persistence, independent keys, sandbox and XPC diagnostics passed. Negative tests verified ad-hoc/missing-credential refusal and metadata versioning. Real Apple signing/notarization, tap installation and same-identity upgrade tests remain blocked on publisher credentials and a published release.

## Developer ID onboarding

- Imported the user-provided Developer ID Application certificate into login Keychain; verified its public key matches the previously generated CSR. Installed Apple's Developer ID G2 intermediate certificate without custom trust overrides. A valid signing identity is now available.
- Configured ignored local signing settings; full builds select the certificate fingerprint to avoid non-ASCII certificate-name locale ambiguity. Fixed inline codesign requirement syntax (`-R =...`); actual Apple-anchor/Developer-ID-OID/team/hardened-runtime/timestamp checks now pass.
- Signed the host and XPC helper successfully. A separate copy with changed build metadata retains the same designated requirement and passes signature verification. This verifies stable code identity, not yet interactive Keychain/TCC behavior across upgrades.
- Notarization cannot proceed until the user creates the local `kclip-notary` credential profile. No credentials requested in chat, no private key exported, no release published, and installed app not replaced during this onboarding step.

## Developer ID notarization and local installation

- Apple accepted submission `b0287e2a-2ef8-4494-84fd-f6c5d24f08eb` for version 0.1.0 build 1. Stapling, strict host/helper Developer ID checks and Gatekeeper assessment passed before and after installation at `/Applications/kclip.app`.
- Previous app retained under ignored work/install-backup; history and Keychain data untouched. Final ZIP checksum verified and copied to deliverables. No public release published. App relaunch and interactive permissions/paste verification remain pending.

## Installed notarized app launch check

- Reconfirmed Apple Accepted, installed host/helper signature, stapled ticket and Gatekeeper Notarized Developer ID acceptance. Launched /Applications/kclip.app successfully; main history UI and Settings responded, existing history loaded and Recording on was visible. Launch at login remains off.
- Direct paste permission check reports Access needed. Opened macOS Device Control and Data Access; the existing entry is labelled kclip-update-test and is off. No permissions changed. User must authorize the actual /Applications/kclip.app before interactive paste verification can proceed.

## Initial public release preparation

- User confirmed interactive Enter-to-paste works after granting Accessibility on the installed notarized build.
- Re-ran core suite: 88 checks, zero failures. Scanned all 142 historical Git blobs for common credential/private-key patterns; no matches. This is a limited pattern scan, not a guarantee that all sensitive data is detectable.
- Verified the final ZIP checksum and arm64 binary minimum macOS version 13.0. Added MIT license at the owner’s request and English public installation/update documentation. Clean-account and older-macOS device coverage remain unverified.

## Public GitHub and Homebrew publication

- Published main and v0.1.0 in the public MIT-licensed SertacOnal/kclip repository. Release assets are the previously notarized ZIP and SHA256SUMS, not a rebuilt app.
- An unauthenticated HTTPS download matched SHA256 `7cc0b4db1dd2622c24bf6ebcba2bdee82ef483ad1145bb04955b3616dcb38a08`.
- Created public SertacOnal/homebrew-tap. Homebrew style and online audit pass after updating the macOS dependency syntax and stanza spacing.
- `brew install --cask --adopt SertacOnal/tap/kclip` adopted the identical existing app successfully. `brew list --cask --versions kclip` reports 0.1.0; `brew upgrade --cask SertacOnal/tap/kclip` correctly reports the latest version is already installed. No distinct-version upgrade is claimed tested.
- Installed Developer ID signature, stapled ticket and Gatekeeper assessment still pass after adoption. User history and Keychain data were not modified by the installation workflow.

## One-command release automation

- Added `scripts/publish.py VERSION --build BUILD`: clean committed main, repository/credential/version checks, core and release-tool tests, persistent notarization state, draft asset verification, public GitHub release and audited tap push.
- Added eight offline regression tests covering version/path validation, interrupted draft upload, mismatched asset refusal, immutable public releases, notarization rejection, interrupted submission ambiguity, source/checksum mismatch and successful resume without re-submitting.
- Core suite remains 88 checks with zero failures. Validated Homebrew 7 temporary-tap style and online audit against the existing 0.1.0 public artifact; temporary trust/tap removed afterwards.
- No new app release was generated to test this tooling. Full end-to-end publication of a new version remains to be exercised on the next intended release; existing real signing/notarization and public download checks are recorded above.

## Settings version and Terminal-based updates

- Added version/build labels from bundle metadata and a dedicated Updates settings page. Owner chose explicit Terminal/Homebrew actions to preserve the main app's network sandbox.
- Bundled fixed commands are copied before signing. Check and update perform Homebrew refresh; update upgrades only kclip (or adopts an identical manual install), then reopens on success. No forced replacement, history/key access, dynamic command interpolation, or new network entitlement.
- Swift build passed. Nine new mocked Homebrew regression tests cover available/current/manual states, malformed response, failed refresh/upgrade, targeted upgrade, safe adoption, and invalid actions. All 17 Python release/update tests pass; app core remains 88/88. Real Settings-to-Terminal launch and the published upgrade are checked separately below.

## 0.1.1 publication and Settings checks

- Apple Accepted submission 1add9d3c-ea84-48cc-a86c-c6c6a19eaf8d; source bce82cbe0300ce041298a15cfd60a1d9657c9771, version 0.1.1 build 2. Published signed/stapled ZIP and updated public Homebrew tap through the new pipeline. GitHub briefly delayed listing a new draft; resuming reused the verified artifact and completed without re-signing/re-submitting. Added bounded metadata visibility retries and two regression tests for future releases (19 Python tests pass).
- Homebrew performed a real 0.1.0 → 0.1.1 upgrade. Installed signature/staple/Gatekeeper checks pass. Native Settings shows Version 0.1.1 (build 2) in General and Updates.
- Check for Updates opened Terminal successfully; Terminal's UI is blocked by the automation tool, so its displayed result was not inspected. Update & Quit closed the app and a new app process appeared, consistent with the successful script's reopen path. Settings reopened correctly; Direct paste remains Allowed and recording remains on. Existing history loaded without renewed Keychain authorization.
- The actual version upgrade was via Homebrew CLI; the new Settings update action was exercised on the already-current version. No claim of a newer-version Settings-triggered upgrade yet.

## GitHub-based in-app update replacement

- User rejected a manual Terminal workaround and requested fully automatic installation based on GitHub releases. The helper-mediated Terminal attempt did not produce a startup receipt and was not published; its source changes were reverted.
- Removed Terminal actions and added pinned Sparkle 2.11.1 with separate downloader/installer services, retaining the GUI network sandbox. Settings now invokes the standard in-app update window. Added signed appcast creation/upload and publisher-key matching checks to the one-command release.
- A separate Sparkle signing key was generated directly in login Keychain; no private key exported. The application embeds only its public key.

## Verified GitHub/Sparkle end-to-end update

- Version 0.1.3/build 4 accepted by Apple (37d83db0-5ca1-4e3c-986f-6c263044e151), published with signed appcast.xml and ZIP; Homebrew style/online audit and tap update passed.
- Prepared a separate publisher-signed, notarized local test copy of the Sparkle integration with lower version metadata (0.1.2/build 3). This test copy was never published.
- From that installed lower-version test copy, native Settings → Updates found the public GitHub 0.1.3 release. Observed the available-update dialog, downloading progress, Ready to Install, and Install and Relaunch. After installation, General showed Version 0.1.3 (build 4). No Terminal launch was used.
- A second native check showed “You’re up to date! kclip 0.1.3 is currently the newest version available.” Existing history remained loaded, recording stayed on, startup stayed off and Direct paste remained Allowed.
- Installed main/helper/Sparkle nested Developer ID signatures, stapled ticket and Gatekeeper acceptance passed after the in-app upgrade. The Homebrew receipt can still reflect its previous managed version; in-app updates intentionally do not edit Homebrew metadata.
- This supersedes the earlier unsupported conclusions about Terminal command launch. The Terminal attempts are no longer part of the shipped code.

## Explicit update networking and first-install startup defaults

- Removed updater construction/startup from application launch. The only initialization path is the Settings → Updates → Check for Updates callback. Automatic checks, downloads and profile sending are disabled before start; automatic updating is disallowed in Info.plist.
- A first-install marker registers the macOS login item once. Existing installations (identified by the established clipboard shortcut preference) retain their status. Later launches never re-register an item disabled in Settings or macOS. Registration failures are logged and the existing permissions screen shows the actual OS status.
- Production compilation passed; 88 core checks and 12 release tests passed. Fresh-account login/reboot behavior has not been tested on a separate account.

- Released and installed 0.1.4/build 5 after notarization acceptance (62ec5439-6d47-49fd-accc-2f66037dc019). Installed nested Developer ID signatures verified. Settings displayed 0.1.4/build 5, recording on and Launch kclip at login checked. Clicking Check for Updates displayed “kclip 0.1.4 is currently the newest version available.”

## 0.1.5 security fixes: publication and installed checks

- Source `8ac29754cf52a4a03afa422a652673b3dc18a743`, version 0.1.5/build 6. Apple accepted submission `f4db7d73-2be9-48a9-ba7b-6c3b65e9518a`; stapling, nested Developer ID checks and Gatekeeper assessment passed. GitHub release and Homebrew tap were published after all automated gates passed.
- Homebrew upgraded this Mac from 0.1.4 to 0.1.5. Installed signature/staple/Gatekeeper checks passed; Settings displayed 0.1.5/build 6, Recording on, Launch at login enabled and Direct paste Allowed. Existing history loaded.
- Automated gates: 88 core checks, 17 release/packaging tests, host-only replay and named-pasteboard integration, four real XPC identity scenarios, and signed release-helper diagnostics passed. Separate debug diagnostics also passed. See [security-fix report](test-reports/2026-12-29-security-fixes.md).
- UI automation selected an existing harmless test entry, but Enter-to-paste into a separate synthetic target did not yield visible text. Manual Cmd-V via automation did populate that target. The cause was not established; do not claim successful end-to-end Enter paste on 0.1.5 from this run. No broad permission changes were made, and this limitation does not invalidate the signed-XPC or clipboard-policy tests. The temporary target was stopped. Physical keyboard verification was pending at that point; the subsequent owner confirmation is recorded below.
- A two-device Handoff test was not performed; current-host-only behavior is covered at the API policy boundary and named-pasteboard integration level.

## 0.1.5 manual Enter-to-paste confirmation

- After installing 0.1.5/build 6, the owner reported testing Enter-to-paste and confirmed that it works. This closes the outstanding manual paste check for this installation.
- Evidence is the owner’s direct confirmation, not a successful UI automation run. The earlier inconclusive automation result is retained above. No additional claim is made about click-to-paste, other applications/devices, or two-device Handoff behavior.
- Documentation-only update; no application code, permissions or release artifacts changed.
