# Doğrulama — 29 Aralık 2026

Ortam: Apple Silicon, macOS 27.2.1, Swift 6.4.2 Command Line Tools. Tam Xcode/XCTest ve Apple code-signing identity kurulu değil.

- Çekirdek: 59 bağımsız kontrol geçti. Hesaplama, limitler, seçimli silme, şifreli dosya, yanlış anahtar/kurcalama, eksik anahtar, güvenli olmayan yol ve hata sırasında orijinal dosyanın korunması.
- Ayrı sandbox diagnostic uygulaması: login Keychain anahtar oluşturma/yeniden okuma, sentetik kasa roundtrip, özel isimli pano ile yakalama ve hassas işaret/duraklatma, gerçek hotkey çakışmasında eski kayıt korunması, ağ bağlantısının EPERM/EACCES ile reddi — geçti.
- Keychain diagnostic öğeleri ve sentetik dosyalar test sonunda kaldırılır. Genel sistem panosu testte okunmaz veya değiştirilmez.
- Gerçek AppKit UI: ilk açılışta izleme kapalı, arama/hesap kutusunda `125*1,20 → 150`, Ayarlar, kısayol kaydı başlangıcı ve Escape ile iptal — gözlendi.
- İmza/entitlement: ad-hoc hardened runtime, App Sandbox true; network.client ve network.server yok. `codesign --verify --strict` geçti.
- İlk release paketinin diskteki boyutu: yaklaşık 424 KiB. İki pencere açıkken ölçülen RSS yaklaşık 118 MiB, anlık CPU %0.0. Bu bir örnek ölçüm; uzun süreli performans ölçümü değildir.

## Henüz fiziksel oturumda denenmeyenler

Kullanıcı oturumunu kesmemek için gerçek ekran kilidi, uyku/uyanma ve logout/login testleri yapılmadı. Otomatik başlatma ayarı varsayılan kapalı bırakıldı. Kullanıcıya ait gerçek pano geçmişiyle çalışma testi yapılmadı; sentetik testler kullanıldı. Uygulama güncellemesi sonrası Keychain izin davranışı ayrıca kullanıcı tarafından doğrulanmalı.

## Kararlar

Kullanıcı bu Mac’te uygun Apple imzası olmadığı için klasik login Keychain kullanımını açıkça onayladı. Data Protection Keychain’in cihaz bağı özellikleri vaat edilmiyor. XCTest eksikliğinde dış paket yüklemek yerine Swift executable test runner kullanıldı. SwiftPM native build engine şu toolchain’de deprecation uyarısı verir; build/test başarılıdır. Klasik Keychain ACL API’leri Apple tarafından legacy/deprecated olarak işaretlidir; tercih edilen yerel backend için bilinçli kullanımdır.
