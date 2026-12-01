# Güvenlik, Gizlilik ve Sınırlamalar

Bu belge, uygulamanın verileri nasıl koruduğunu **ve korumadığını** dürüstçe açıklar.

## Veri nerede saklanır?
| Platform | Konum | Koruma |
|---|---|---|
| Android | Uygulamanın özel dizini (`/data/data/com.furkanbaykal.furkan_saglik/`) | Diğer uygulamalar erişemez; Android 10+ cihazlarda dosya tabanlı cihaz şifrelemesi ile korunur. `allowBackup=false` (Google yedeklemesine gitmez). |
| Windows | `%APPDATA%\Furkan Baykal\FURKAN SAGLIK MERKEZI\` | Windows kullanıcı hesabı izinleriyle korunur. Aynı hesaba erişen kişi dosyayı okuyabilir. BitLocker açıksa disk şifrelidir. |

## Şifreleme
- SQLite veritabanı **uygulama düzeyinde şifrelenmemiştir.** Bu bilinçli bir tercih değil, ücretsiz ve çapraz platform bir şifreli SQLite çözümünün (SQLCipher) Windows derlemesini karmaşıklaştırması nedeniyle 1.0 sürümünde ertelenmiş bir özelliktir.
- Uygulama hiçbir yerde "verileriniz şifrelidir" iddiasında bulunmaz.

## Giriş (doğum tarihi)
- Her açılışta doğum tarihi sorulur. Bu **güçlü bir kimlik doğrulama değildir**; doğum tarihinizi bilen biri uygulamaya girebilir. Amaç, telefonu eline alan birinin verileri anında görmesini engellemektir.
- Gerçek koruma için telefonunuzda ekran kilidi (PIN/biyometri), bilgisayarınızda Windows parolası kullanın.

## Ağ trafiği
Uygulama yalnızca şu adreslerle iletişim kurar:
| Hedef | Ne zaman | Gönderilen |
|---|---|---|
| `www.google.com/generate_204`, `cp.cloudflare.com`, `www.msftconnecttest.com` | Açılışta internet kontrolü | Hiçbir kişisel veri |
| `raw.githubusercontent.com` | Uzaktan AI yapılandırması | Hiçbir kişisel veri |
| Furkan AI sunucusu (Cloudflare) → Google Gemini / Groq | Yalnızca AI özelliği kullanıldığında ve onay verildiyse | Soru, kullanıcının eklediği dosya, minimum sağlık bağlamı |
| `text.pollinations.ai` | Sunucu yoksa/erişilemezse, yalnızca metin | Soru ve minimum sağlık bağlamı |
| `api.fda.gov` | İlaç bilgisi aranırken | İlacın etken madde adı |
| `tile.openstreetmap.org` | SOS haritası açıkken | Harita karo koordinatları |

**Asla gönderilmeyenler:** ad, soyad, doğum tarihi, telefon numaraları, acil kişiler, konum (kullanıcı paylaşmadıkça).

## AI onayı
- İlk AI kullanımında ne gönderileceğini açıklayan bir onay ekranı gösterilir. Onay verilmeden hiçbir istek yapılmaz.
- *Ayarlar → Furkan AI* bölümünden onay geri alınabilir ve "sağlık geçmişimi bağlam olarak kullan" kapatılabilir.
- Üçüncü taraf AI sağlayıcılarının ücretsiz katmanlarında gönderilen içerik sağlayıcının koşullarına tabidir.

## Günlükler
`FlutterError.onError` ve `runZonedGuarded` yalnızca hata **türünü** kaydeder; mesaj içeriği, kullanıcı verisi veya AI yanıtı günlüğe yazılmaz.

## Gizli bilgiler
- APK/EXE içinde API anahtarı **yoktur** (CI'da `grep` ile doğrulanabilir).
- Android imzalama anahtarı ve `key.properties` depoda **yoktur** (`.gitignore`).
- `config/ai_config.json` yalnızca herkese açık sunucu adresini içerir.

## Veri silme
*Ayarlar → Tüm verilerimi sil*: onay kutusuna "SİL" yazıldıktan sonra tüm tablolar boşaltılır ve dosya kasası (yüklenen belge/fotoğraf/DICOM kopyaları) silinir. Windows kaldırıcısı verilerin silinmesini ayrıca sorar.

## Tıbbi güvenlik
- Tanı, reçete, doz değişikliği yok; AI sistem istemi ve arayüz metinleriyle iki katmanda uygulanır.
- Kırmızı bayrak belirtilerinde (göğüs ağrısı, inme bulguları, nefes darlığı, intihar düşüncesi vb.) AI beklenmeden yerel olarak acil kartı gösterilir.
- Tahlil OCR'ında okunamayan değerler tahmin edilmez; kullanıcı her değeri onaylamadan kaydedilmez.
- Görsel/foto analizlerinde "tahmini" etiketi kullanılır; kalori tahminleri ve cilt değerlendirmeleri kesin sonuç olarak sunulmaz.

## Bilinen sınırlamalar
- 112'ye otomatik konum gönderimi yoktur (resmî bir entegrasyon bulunmamaktadır).
- Windows'ta telefon araması/SMS yoktur.
- Uygulama bir tıbbi cihaz değildir ve tıbbi cihaz mevzuatı kapsamında onaylı değildir.
