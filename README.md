# kclip

Hafif, ağ erişimi olmayan macOS pano geçmişi. Swift/AppKit ile yazılmıştır; harici paket, Electron, web sunucusu veya Docker kullanmaz.

## Çalıştırma

macOS 13+ ve Apple Command Line Tools gerekir.

```sh
./scripts/build.sh
open dist/kclip.app
```

`dist/kclip.app` uygulamasını Applications klasörüne taşıyabilirsiniz. Otomatik başlatmayı etkinleştirmeden önce uygulamayı kalıcı konumuna yerleştirin. Yerel build ad-hoc imzalıdır; App Store/Developer ID dağıtımı veya notarization değildir. `KCLIP_SIGN_IDENTITY` ile kendi uygun imzanız kullanılabilir.

Kayıt **varsayılan olarak açıktır**; yalnızca yeni kopyalanan metinler kaydedilir. Bu sürüme ilk geçişte önceki kapalı varsayılan açık duruma geçirilir. Sonrasında elle kapatma tercihi korunur. macOS pano veya Keychain izni isteyebilir.

## Kullanım

- Menü çubuğundaki pano simgesinden açın. Başlangıç kısayolu `⌘⇧V`; **Settings → General → Clipboard shortcut → Change** ile kendi tuş kombinasyonunuzu kaydedin. **Use ⌘⇧V & take over** varsayılanı geri yükler ve macOS exclusive kayıt ile paylaşılan kısayolların önüne geçer. Başka bir uygulama exclusive kayıt tutuyorsa işlem hata verir ve önceki kısayol korunur. Bu sürüme ilk geçişte eski kısayol ⌘⇧V olur; daha sonraki özel seçimler korunur.
- Arama kutusu yalnızca pano geçmişini filtreler.
- Oklarla kayıt seçip Enter’a basın veya bir kayda tek tıklayın: kclip, önceki uygulamayı öne getirip Cmd-V gönderir. İlk kullanımda **Settings → Permissions → Open macOS Settings…** üzerinden macOS Erişilebilirlik izni gerekir. İzin yoksa metin panoya kopyalanır ve Permissions sekmesinde açıklama gösterilir; tekrar tekrar uyarı penceresi açılmaz. Command/Shift ile tıklama yalnızca çoklu seçim yapar. Odak/pano değişirse doğrudan yapıştırma iptal edilir.
- Command/Shift ile birden fazla satır seçip **Seçileni sil** kullanın. **Tümünü sil** ayrıca onay ister. Silme şifreli dosyaya da uygulanır.
- Varsayılan: 100 kayıt / 7 gün. Ayarlardan 50–1000 kayıt ve 1–90 gün seçilebilir. Her kayıt en fazla 64 KiB, toplam metin en fazla 4 MiB olur. Eski kayıtlar yeni kopyalama, açma veya açık oturumdaki periyodik bakımda temizlenir.
- Uygulama hariç tutma listesi bundle ID kullanır. Ön plandaki uygulama kaynak tahminidir; kesin kaynak tespiti değildir. Parola yöneticileri için varsayılan dışlamalar ve hassas pano işaretleri kullanılır.
- **Settings → General → Recording**, ana pencere veya menü çubuğundan kaydı 5 dakika, 30 dakika veya 1 saat duraklatabilirsiniz. Süre dolunca otomatik devam eder; duraklatılırken kopyalanan metinler sonradan kaydedilmez. Duraklatma bitiş zamanı uygulama yeniden açılsa da korunur. **Turn off until I resume** elle açılana kadar kapatır; **Resume recording** hemen devam eder. Oturum açılışında başlatma ayarı General bölümündedir.

## Güvenlik

Geçmiş AES-256-GCM ile şifrelenir. Anahtar yalnızca macOS **login Keychain** içinde, oluşturucu uygulamaya özel ACL ile saklanır. Kullanıcının Mac giriş parolası uygulama tarafından alınmaz veya saklanmaz. Dosyada ve loglarda açık metin geçmiş tutulmaz.

Bu yerel sürümün backend’i açıkça login Keychain’dir; Data Protection Keychain, Secure Enclave veya donanımsal cihaz bağı iddiası yoktur. Kullanıcı bu seçimi Apple imzası bulunmayan yerel ortam için onaylamıştır. Güncelleme/ad-hoc imza değişikliği macOS erişim iznini tekrar gerektirebilir. Anahtar yoksa veya erişim reddedilirse kasa kapalı kalır; otomatik yeni anahtarla geçmişin üzerine yazılmaz.

Sandbox açık; ağ istemci/sunucu yetkileri yok. Telemetri, bulut, içerik loglama ve uzaktan güncelleme yoktur. Ayrıntılar ve tehdit sınırları: [SECURITY.md](SECURITY.md).

## Testler

```sh
./scripts/verify.sh
./scripts/diagnostics.sh
```

Test çalıştırıcısı XCTest gerektirmez, yalnızca Swift ve sentetik veriler kullanır; başarısızlıkta nonzero exit verir. Diagnostics ayrı sandbox uygulaması üretir, ayrı/geçici Keychain öğesi ve özel isimli pano kullanır; gerçek sistem panosunu okumaz/değiştirmez. Sistem izin penceresi gerekirse size aittir.

Kaynaklar: `KclipCore` geçmiş/şifreli depo; `KclipPlatform` Keychain, kısayol ve pano adaptörleri; `KclipApp` AppKit arayüzü. Kaynak kod ile çalışma zamanı kasası ayrı tutulur.

### İzin durumunu kontrol etme
Settings → Permissions, doğrudan yapıştırma erişimini yardımcı süreçten sorgular ve isteğe bağlı otomatik başlatma durumunu gösterir. Settings açılınca, pencereye geri dönünce veya Check again ile yenilenir. Open macOS Settings… ilgili izin ekranını açar; izin kullanıcı tarafından etkinleştirilir. Yerel ad-hoc güncelleme sonrası açık görünen eski izin geçersiz olabilir; kclip iznini kapatıp açmak ve uygulamayı yeniden başlatmak gerekebilir. Yardımcı süreç yanıt vermezse kontrol beş saniyede zaman aşımına uğrar; izin verilmiş varsayılmaz.

## Public release preparation

Publisher signing and per-user encryption are independent. Users generate their own local vault key; no shared encryption key or end-user signing certificate is shipped. Developer ID signing, notarization and Homebrew packaging are prepared in `scripts/release.py`. This is not yet a notarized public release. See [the release runbook](docs/RELEASING.md) for account setup, migration, testing and publishing. Initial release packaging supports Apple Silicon only.
