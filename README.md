# kclip

Hafif, ağ erişimi olmayan macOS pano geçmişi ve hesap makinesi. Swift/AppKit ile yazılmıştır; harici paket, Electron, web sunucusu veya Docker kullanmaz.

## Çalıştırma

macOS 13+ ve Apple Command Line Tools gerekir.

```sh
./scripts/build.sh
open dist/kclip.app
```

`dist/kclip.app` uygulamasını Applications klasörüne taşıyabilirsiniz. Otomatik başlatmayı etkinleştirmeden önce uygulamayı kalıcı konumuna yerleştirin. Yerel build ad-hoc imzalıdır; App Store/Developer ID dağıtımı veya notarization değildir. `KCLIP_SIGN_IDENTITY` ile kendi uygun imzanız kullanılabilir.

İlk açılışta **izleme kapalıdır**. “İzlemeyi başlat” açıklamasını onaylayınca yalnızca bundan sonra kopyalanan metinler kaydedilir. macOS pano veya Keychain izni isteyebilir. Hesap makinesi için izleme açılması gerekmez.

## Kullanım

- Menü çubuğundaki pano simgesinden açın. Başlangıç kısayolu `⌥ Space`; **Ayarlar → Açma kısayolu → Değiştir** ile kendi tuş kombinasyonunuzu kaydedin. Çakışmada eski kısayol korunur.
- Arama kutusu geçmişi filtreler; `125*1,20`, `(12+8)/4`, `200*20%` gibi ifadeleri hesaplar. `%` her zaman 100’e bölme anlamındadır; `200+20%` sonucu `200.2` olur. Binlik ayırıcı desteklenmez.
- Oklarla kayıt seçin, Enter veya çift tıklamayla kopyalayın; hedef uygulamada `⌘V` ile yapıştırın. Otomatik yapıştırma ve Accessibility izni yoktur.
- Command/Shift ile birden fazla satır seçip **Seçileni sil** kullanın. **Tümünü sil** ayrıca onay ister. Silme şifreli dosyaya da uygulanır.
- Varsayılan: 100 kayıt / 7 gün. Ayarlardan 50–1000 kayıt ve 1–90 gün seçilebilir. Her kayıt en fazla 64 KiB, toplam metin en fazla 4 MiB olur. Eski kayıtlar yeni kopyalama, açma veya açık oturumdaki periyodik bakımda temizlenir.
- Uygulama hariç tutma listesi bundle ID kullanır. Ön plandaki uygulama kaynak tahminidir; kesin kaynak tespiti değildir. Parola yöneticileri için varsayılan dışlamalar ve hassas pano işaretleri kullanılır.
- Ayarlardan oturum açılışında başlatmayı etkinleştirebilir, menüden izlemeyi duraklatabilirsiniz.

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

Kaynaklar: `KclipCore` hesaplama/geçmiş/şifreli depo; `KclipPlatform` Keychain, kısayol ve pano adaptörleri; `KclipApp` AppKit arayüzü. Kaynak kod ile çalışma zamanı kasası ayrı tutulur.
