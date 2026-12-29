# kclip — tasarım önerisi

Durum: 29 Aralık 2026 tarihinde kullanıcı tarafından onaylandı.

Uygulama kararı: Kullanıcı, bu Mac’te Apple imzası olmadığı için klasik login Keychain kullanımını açıkça kabul etti. Bu yerel sürümde Data Protection Keychain/ThisDeviceOnly yoktur; anahtar uygulama ACL’siyle korunur. Donanımsal cihaz bağı ve parola değişiminden bağımsız taşınamazlık iddiası yoktur. Kod değişikliği sonrası macOS tekrar izin isteyebilir. Aşağıdaki ilk tercih bu kararla yerel sürüm için değiştirilmiştir.
Hedef konum: /Users/sertaconal/Repos/kclip. Başka projeler değiştirilmeyecek.

## Amaç
Raycast yerine hafif, klavyeyle kullanılan, yerel bir macOS pano geçmişi ve hesap makinesi. Kullanıcı pano verisinin çalınmasına karşı koruma istiyor; mutlak güvenlik garantisi verilmeyecek.

## Yaklaşım ve alternatifler
- Kullanıcı kalıcı geçmiş istediğinden yalnızca RAM yaklaşımı elendi.
- Kullanıcı her seferinde ayrı parola girmek yerine Mac oturumu üzerinden erişim istediğinden ayrı kasa parolası ilk sürümde yok.
- Seçilen yaklaşım: yerel Swift/AppKit uygulaması, CryptoKit ile şifreli dosya ve macOS Keychain ile korunan rastgele anahtar. Giriş parolasını istemek, kaydetmek veya uygulama içinde ondan anahtar türetmek yok. Web passkey kullanılmıyor.
- Electron, web sunucusu, Docker, uzak servis, üçüncü taraf çalışma zamanı veya paket bağımlılığı yok.

## Kullanım
Menü çubuğundan veya değiştirilebilir global kısayoldan (öneri Option-Space) tek pencere açılır. Kısayol çakışması görünür hata verir; başka uygulamanın kısayolu zorla alınmaz.
Arama alanı metin geçmişini filtreler; geçerli aritmetik ifadede sonuç gösterir. Ok tuşları seçim, Enter seçilen metni/sonucu panoya kopyalama, Escape kapatma. Ardından kullanıcı Command-V ile yapıştırır; Accessibility/Input Monitoring izni ve otomatik tuş gönderimi ilk sürümde yok.
Sadece metin: resim, dosya, zengin metin ve pano dışı ekran/klavye takibi yok. Son 100 kayıt, kayıt başına en fazla 64 KiB UTF-8, toplam açık metin yükü en fazla 4 MiB; büyük giriş atlanır. Tekrar kopyalama kaydı en üste taşır. Yaş sınırı varsayılan 7 gün. Bunlar geliştirici önerisi; ayarlardan sınırlar değiştirilebilir.
Kullanıcının açık gereksinimi: Ayarlarda tuş kombinasyonunu kaydederek global açma kısayolunu kendisi seçer ve sonradan değiştirir. Yeni kısayol kaydı başarısızsa eski çalışan kısayol korunur; menü çubuğu her zaman alternatif erişim sağlar. Tek kayıt silme, çoklu seçimle yalnızca seçilen kayıtları silme ve tüm geçmişi temizleme bulunur. Seçili kayıtları silme arama filtresinden bağımsız olarak sadece açıkça seçilen kayıt kimliklerine uygulanır. Tüm geçmişi temizleme öncesinde açık onay istenir. Silme, şifreli kalıcı depoya da uygulanır; uygulama yeniden açılınca silinen kayıtlar geri gelmez. İzlemeyi duraklatma, uygulamaları hariç tutma ve oturum açılışında başlatma seçenekleri bulunur. İlk açılışta neyin kaydedildiği açıklanır ve pano takibi kullanıcı başlatınca etkinleşir.

## Şifreli saklama
CryptoKit AES-GCM ve kriptografik rastgele 256 bit anahtar kullanılır. Her yazımda yeni nonce; sürümlü dosya başlığı doğrulanmış ek veri olarak korunur. Algoritma uygulaması yazılmaz; Apple API kullanılır.
İçerik, zaman damgaları ve kaynağa ilişkin kayıt metadatası birlikte şifrelenir. Diskte JSON/SQLite açık metin geçmiş, indeks veya geçici açık metin dosya bulunmaz. Şifreli dosya atomik yenilenir; dizin 0700, dosya 0600. Geçmiş App Support içindeki özel dizinde, kod deposu dışında tutulur. Dosya boyutu ve dosya sistemi tarihleri gizlenmiş sayılmaz.
Anahtar ayrı Keychain öğesinde saklanır. Tercih Data Protection Keychain, WhenUnlockedThisDeviceOnly, senkronizasyon kapalı, yalnızca kclip uygulama kimliği için erişim. macOS için bu niteliklerin ve imzalama/entitlement koşullarının gerçek kurulum üzerinde doğrulanması zorunlu. Uygulama kimliği kararlı olmalı; güncellemede anahtara erişim davranışı test edilmeli. Ortamda gerekli imzalama yeteneği yoksa güvenlik sessizce düşürülmez: uygulanabilir güvenli dağıtım seçeneği kullanıcıya bildirilir; düz metne veya anahtarı dosyaya yazmaya geri dönülmez.
Oturum açma Keychain erişimini mümkün kılar; ilk erişimde macOS izin isteyebilir. Varsayılan olarak her pencere açılışında biyometri sorulmaz. Anahtar uygulama dosyalarının içine gömülmez. Keychain erişimi reddedilirse kasa kilitli kalır ve kayıt yapılmaz.
Kullanıcı çıkışı, kilit veya uyku sırasında geçmiş arayüzü gizlenir, kayıt durur, çözümlenmiş kayıt ve anahtar referansları bırakılır. Kilit açıkken bildirim gelmediği/erişim reddedildiği durumlar güvenli şekilde ele alınır. Swift/işletim sistemi belleğindeki kopyaların eksiksiz sıfırlanması garanti edilmez. Açılışta panoda bekleyen eski içerik kendiliğinden kaydedilmez; kilit açılmasından sonraki yeni kopyalar izlenir.

## Güvenlik sınırları
- Yalnızca şifreli dosyanın ele geçirilmesi, anahtar olmadan geçmişi okumaya yetmez.
- Anahtar aynı cihaza ve kullanıcı güvenlik bağlamına bağlı tutulur; iCloud'a senkronize edilmez. Başka Mac'e taşınabilirlik/kurtarma ilk sürüm kapsamı dışındadır.
- Keychain silinirse veya anahtar geri alınamazsa geçmiş kurtarılamaz. Bu durum otomatik sıfırlama ile gizlenmez. Kullanıcıya kilitli geçmişi koruma veya açıkça sıfırlama seçeneği verilir.
- Bozuk/kurcalanmış dosyada doğrulama başarısızlığı görünür hata verir; orijinal veri üzerine yazılmaz.
- Ekran kilidi tek başına tüm macOS Keychain türlerini kilitli varsaymak için kullanılmaz; seçilen Keychain türü ve uygulamanın kilit davranışı ayrı ayrı doğrulanır.
- Açık kullanıcı oturumundaki kötü amaçlı yazılım, yetkili ekran/pano okuyucusu veya ele geçirilmiş işletim sistemi bu tasarımın kesin engelleyebileceği tehditler değildir. Normal sistem panosuna kopyalanan metni başka uygulamalar okuyabilir.
- Hassas/geçici pano işaretlerini taşıyan içerikler ve kullanıcı tarafından hariç tutulan uygulamalar kaydedilmez. Tüm parolaların veya sırların otomatik tanınacağı iddia edilmez; kaynak tespiti garantili değilse bu sınırlılık arayüzde belirtilir.
- App Sandbox, ağ istemci/sunucu yetkileri olmadan imzalı uygulama; analitik, otomatik güncelleme bağlantısı, uzaktan kod veya eklenti yok. Pano içeriği/hesap ifadeleri loglanmaz.
- Silme mantıksal silmedir; APFS/Time Machine/SSD geçmiş kopyalarından fiziksel silme garantisi verilmez. Tüm geçmişi temizlemede mevcut kasa anahtarı yenilenebilir; eski anahtarın yedeklerden yok olduğu iddia edilmez.

## Hesap makinesi
Yerel, sınırlı bir tokenizer/parser: +, -, *, /, parantez, tekli eksi, ondalık sayılar. % açıkça yüzdeye bölme anlamındadır (20% = 0.2); bağlama göre gizli hesap yok. Nokta ve uygun biçimde virgüllü ondalık giriş; binlik ayırıcı yok. Kabuk, JavaScript eval veya genel amaçlı ifade çalıştırma yok. Uzunluk/derinlik sınırı, sıfıra bölme ve taşma hataları. Hassas finansal hesaplama garantisi verilmez.

## Hafiflik ve doğrulama
Tek süreç; arayüz kapalıyken ağır çalışma yok. Pasteboard changeCount düşük sıklıklı zamanlayıcıyla kontrol edilir; duraklatma/kilitte içerik okunmaz. Disk yazımları birleştirilir, çözülmüş geçmiş yalnızca gerektiğinde tutulur. Kesin RAM/CPU vaatleri yerine gerçek boşta tüketim ölçülür.
Testler sentetik pano verisiyle yapılır: hesap parser doğruluğu/limitleri, kayıt sınırları ve hariç tutma, şifreli yaz/oku, yanlış anahtar/kurcalama reddi, disk dosyalarında sentetik açık metin bulunmaması, yeniden açılışta geçmiş, Keychain reddi, kilit/uyku davranışı, kullanıcının kısayol seçmesi/değiştirmesi ve çakışmada eski kısayolun korunması, arama ve kopyalama, tekli/çoklu seçimle silme, tümünü silme ve yeniden açılışta silinen kayıtların dönmemesi. Gerçek mevcut pano içeriği test raporuna alınmaz.
Teslim: kaynak depo, testler, Türkçe kullanım ve güvenlik belgesi, yerel çalıştırılabilir .app ve üretilebilir build komutu. Uygulama konumu/kod imzalama doğrulaması kurulumda raporlanır.

## Geliştiriciye bırakılanlar
AppKit düzeni, renkler, dahili dosya organizasyonu, test çerçevesi, uygun zamanlayıcı aralığı ve güvenlik hedeflerini koruyan veri yapıları. Yeni güvenlik izinleri, kurtarma/bulut, diğer projeler veya veri göçleri eklenmez.

## Kaynaklar
https://developer.apple.com/documentation/security/ksecattraccessible
https://developer.apple.com/documentation/security/restricting-keychain-item-accessibility
https://support.apple.com/en-gb/guide/keychain-access/kyca2429/mac
