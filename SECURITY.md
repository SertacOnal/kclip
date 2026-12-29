# Güvenlik modeli

## Saklama ve anahtar

CryptoKit AES.GCM, 256 bit SecRandomCopyBytes anahtarı, her yazmada taze nonce ve doğrulanan sürüm başlığı kullanılır. Pano metni, tarih ve tahmini kaynak birlikte şifrelenir. Kasa atomik değiştirilir; dizin 0700, dosya 0600. Formatı tanınmayan/bozuk kasa, yanlış veya eksik anahtar durumunda okuma başarısızdır. Uygulama mutasyonları önce mevcut kasayı doğrular; böyle bir hatayı boş geçmiş sanıp dosyanın üzerine yazmaz.

Çalışma zamanı dosyası sandbox’ın Application Support/kclip/history.kcv konumundadır (normal kurulumda `~/Library/Containers/local.kclip/Data/Library/Application Support/kclip/history.kcv`). Kaynak deposuna yazılmaz. Pano metnini içeren açık metin geçici dosya veya log üretilmez. Dosya uzunluğu, dosya sistemi zamanları ve uygulama ayarları şifreli değildir.

Kullanıcının onayladığı yerel backend **klasik login Keychain** (bu Mac’te varsayılan Keychain’in login olduğu doğrulandı): `local.kclip.history.v1` servisi, `vault-key` hesabı, yalnızca oluşturucu imzalı uygulamanın güvenildiği ACL, senkronizasyon kapalı. Giriş parolasından uygulama içinde anahtar türetilmez. Keychain’i açma/yetkilendirme macOS’a bırakılır. “Her uygulama erişebilir” ACL’si verilmez. Kod imzası değişen build için işletim sistemi izin isteyebilir; bu izin otomatik verilmez veya atlanmaz.

Bu backend, ThisDeviceOnly/Secure Enclave cihaz bağı sağlamaz. Şifreli geçmiş dosyasının **tek başına** çalınması okumaya yetmez; Keychain ve onu açma olanağının birlikte ele geçirilmesi ayrı bir tehdittir. Data Protection Keychain’e ileride geçiş, uygun Apple imzası/provisioning ve açık veri göçü gerektirir; sessiz backend değişimi yoktur.

## Çalışırken

- App Sandbox açık, network.client/network.server yetkileri yoktur. Kendi web sunucusu, telemetri, analiz SDK’sı, uzaktan script yoktur; ayrı Sparkle güncelleme süreçleri aşağıda açıklanmıştır.
- Ekran kilidi, uyku ve kullanıcı oturumu değişiminde arayüz kapanır; kayıt durur; görüntülenen kayıtlar bırakılır. İşletim sistemi oturum durumu ayrıca kontrol edilir. Kilit açılınca panoda bekleyen eski içerik kaydedilmez.
- Anahtar önbelleğe alınmaz; her kasa işlemi Keychain üzerinden anahtarı alır. Pencere kapalıyken çözümlenmiş geçmiş yalnızca işlem süresince kullanılır. Swift/OS bellek kopyalarının sıfırlanması, swap/crash dump içeriğinin yokluğu garanti edilmez.
- Genel pano başka uygulamalarca okunabilir. Kullanıcı seçilen kaydı panoya kopyaladığında içerik tekrar sistem panosundadır. 0.1.5 itibarıyla bu yazım currentHostOnly ile cihazla sınırlanır; transient işareti uyumlu pano yöneticilerinden yeniden kaydetmemelerini ister. kclip bunu tüm uygulamalardan gizleyemez.
- Hassas/geçici/otomatik pano işaretleri atlanır. Her parola yöneticisi veya kaynak bu işaretleri koymaz. Kaynak dışlaması öndeki uygulamayı kullanır; arka planda pano yazan gerçek kaynak kesin tespit edilemez. Sırlarla çalışırken duraklatın.
- Modern macOS pano erişim izni ve Keychain izinleri işletim sisteminin denetimindedir. Uygulama güvenlik uyarılarını atlatmaz.

## Silme, kurtarma ve riskler

Silme şifreli kasayı günceller. Diskin APFS snapshot’ları, Time Machine, SSD blokları veya mevcut sistem panosu temizlenmez. Fiziksel güvenli silme/cryptographic erasure garantisi yoktur. Tüm geçmişi silme normal kasayı doğruladıktan sonra boş kasa yazar; anahtar değişmez.

Keychain anahtarı kaybolursa kurtarma parolası yoktur. Hata durumunda mevcut kasa korunur. “Kilitli / bozuk kasayı sıfırla” ayrı açık onayla dosyayı ve Keychain öğesini siler, izlemeyi kapatır. Bu işlem eski geçmişi kurtarmaz.

Açık kullanıcı oturumunu/işletim sistemini ele geçiren kötü amaçlı yazılım, yetkili ekran kaydı, aynı kullanıcıyla dosya değiştirme ve güvenilmeyen build zinciri kapsam dışında kalan risklerdir. “Hiçbir şekilde çalınamaz” garantisi verilmez. Açık kaynak ve sandbox riski azaltır; mutlak güvenlik oluşturmaz.

## Doğrulama

`verify.sh`: süreli duraklatma ve yeniden başlatmada tercih koruma, geçmiş kotası/silme, şifreli saklama, kurcalama/yanlış anahtar reddi ve kapalı pano yakalama kuralları.
`diagnostics.sh`: gerçek Apple Security/CryptoKit API’leriyle sentetik sandbox kasası, özel isimli pano ile hassas işaret/duraklatma, hotkey çakışması ve sandbox’ın giden soketi reddetmesi. Üretim Keychain öğesine ve gerçek genel panoya dokunmaz.

Gerçek ekran kilidi, uyku ve yeniden giriş testi kullanıcı oturumunu keser; yapılmadığı sürece doğrulandı diye raporlanmaz. Keychain ACL güncelleme izinleri ve otomatik oturum başlangıcı dağıtım konumuyla birlikte kullanıcı tarafından doğrulanmalıdır.

Keychain API bu sürümde macOS’un varsayılan klasik Keychain yapılandırmasını izler. Varsayılanı elle farklı kasaya değiştirilmiş başka bir Mac’te bunun oturum açılışıyla otomatik açılacağı varsayılmamalıdır.

Kayıt kullanıcı isteğiyle varsayılan açık hale getirilmiştir. Süreli duraklatma bitince pano değişim sayacı sıfırlanır; duraklatma sırasında biriken içerik yakalanmaz. Elle kapatma tercihi süre sonu tarafından geçersiz kılınmaz. Oturum kilidi ve kalıcı kayıt hataları, süre dolsa bile kaydı engellemeye devam eder.

## Doğrudan yapıştırma yardımcısı

Ana uygulamanın App Sandbox ve ağ yasağı korunur. Otomatik yapıştırma, paket içindeki `local.kclip.paste` XPC yardımcısında gerçekleşir. Bu yardımcı App Sandbox içinde çalışmaz; başlangıçta ayrı bir Seatbelt profili uygulayarak tüm ağ erişimini ve `~/Library/Containers/local.kclip` içindeki dosyalara okuma/yazmayı yasaklar. Profil uygulanamazsa kapanır. Bu API eskimiş olduğundan farklı macOS sürümlerinde yeniden doğrulanmalıdır.

Yardımcı sadece aynı uygulama paketinden gelen, beklenen uygulama kimliği ve yayıncının Apple Developer ID/Team ID şartını sağlayan XPC istemcisini kabul eder. Bağlantıdaki mesaj göndericisi ayrıca macOS NSXPC kod imzası şartıyla doğrulanır; ana uygulama da yardımcının kimliğini sınırlar. Mesajlarda metin/anahtar yoktur; hedef PID ve pano değişim sayacı aktarılır. Yardımcı pano metnini okumaz; yalnızca kullanıcı seçiminden sonra önceki uygulamayı öne getirip Cmd-V gönderir. macOS Erişilebilirlik izni gerekir ve kullanıcı tarafından verilir. Bu izin işletim sistemi düzeyinde geniş uygulama kontrolü yetkisidir; yardımcıda klavye dinleme veya keylogger yoktur.

Kilitli oturum, kaybolan hedef, değişen ön plan uygulaması/pano, basılı kısayol tuşları ve zaman aşımı durumları kontrol edilir. Başka bir uygulamaya odağın geçmesi yapıştırmayı iptal eder. Cmd-V gönderilmesi hedef uygulamanın metni kabul ettiğini doğrulamaz; hedefin davranışı uygulamaya bağlıdır. Terminal gibi uygulamalar yapıştırılan metni kendi kurallarıyla işleyebilir. Yardımcı Enter göndermez.

The XPC helper cannot reliably obtain the interactive session through CGSessionCopyCurrentDictionary. The GUI app owns activation, focus waiting and session checks. The helper obtains fresh session authorization from its authenticated hosting app immediately before the final posting checks, with a 500 ms fail-closed timeout. The app authorizes only while a paste request is pending and its session is available; session lock cancels pending work. Clipboard, foreground target, modifiers and Accessibility are rechecked by the helper before posting.

## Publisher identity and per-user keys

The distribution certificate identifies the publisher; it is never used to encrypt clipboard history. Each macOS account's vault uses independently generated random key material in its own non-synchronizing login Keychain entry. Ordinary reinstall/upgrade preserves that key. The release pipeline rejects ad-hoc/non-Developer-ID signatures and requires Apple's notarization acceptance before producing the final package. No signing private key, vault key or notarization credential belongs in the repository or release artifact. The initial signed release has been installed and its direct-paste behavior confirmed by the owner. Homebrew adoption and a 0.1.0 → 0.1.1 upgrade are verified on the maintainer’s Mac; history remained available and direct-paste permission remained Allowed. Clean-account permission behavior and other macOS versions still need separate validation.

## In-app updates

Settings uses Sparkle 2.11.1, pinned to the official binary package SHA256. Terminal command launch was removed because macOS rejected it. The clipboard GUI retains App Sandbox without the network-client entitlement. Sparkle's bundled downloader and installer services perform network transfer and installation separately; these prebuilt services are not App Sandbox restricted. They are trusted publisher-signed code, not a guarantee that every subprocess is network isolated. The existing paste helper still enforces its network/vault deny profile.

The GUI receives only the two Sparkle installer Mach-lookup exceptions (`local.kclip-spks`, `local.kclip-spki`). Clipboard history and the per-user vault key are not passed to Sparkle. The updater is not constructed or started at launch or on Settings/tab navigation. Only the explicit Check for Updates button creates it. Before starting it, automatic checks, automatic downloads and system-profile sending are forced off, including any previously persisted Sparkle preferences. Automatic updating is also disallowed in the bundle configuration. GitHub necessarily sees update download requests, including normal network metadata such as IP address.

Updates are served over HTTPS from GitHub Releases. Both the appcast and the ZIP are signed using Sparkle's Ed25519 tools and a separate publisher key stored in the maintainer's login Keychain (`kclip-updates`). Only its public key is embedded in the app. The app requires a signed feed, matching feed bundle identifier, and archive verification before extraction; updated code also uses Developer ID signing and notarization. A compromised publisher/build chain remains a risk. The public feed signature is verified by the release tooling after generation.

Homebrew is still supported. Sparkle updates the application bundle, not Homebrew's receipt or the history/key store. A subsequent Homebrew upgrade may reinstall the current bundle; avoid simultaneous update operations.

## Security hardening in 0.1.5

Builds use fresh staging directories and validate bundle inventory and symlink containment before signing. Production paste XPC peers require the expected identifier and Developer ID publisher, with connection-bound message validation. Clipboard replay is marked current-host-only and transient. See the [fix verification report](docs/test-reports/2026-12-29-security-fixes.md) for regression tests and remaining limits.
