# Kurulum Rehberi — FURKAN SAĞLIK MERKEZİ 1.0.0

Bu rehber uygulamanın Android telefonlara ve Windows bilgisayarlara kurulumunu adım adım anlatır.

---

## 1. Android kurulumu

### Dosya
Tek dosya: **`FurkanSaglik.apk`** — hem yeni (64 bit) hem eski (32 bit) Android telefonlarda çalışır.

**Gereksinim:** Android 7.0 (API 24) veya üzeri, yaklaşık 150 MB boş alan.

### Adımlar
1. APK dosyasını telefona indirin (veya bilgisayardan USB/Drive ile aktarın).
2. Dosyaya dokunun. Telefon *"Bu kaynaktan uygulama yüklenmesine izin verilmiyor"* derse **Ayarlar**'a dokunun ve **"Bu kaynaktan izin ver"** seçeneğini açın, geri dönün.
3. **Yükle** → **Aç**.
4. Google Play Protect bir uyarı gösterebilir (uygulama Play Store'dan gelmediği için). **"Yine de yükle"** seçeneğiyle devam edebilirsiniz. Uygulama, sürüm imzası ile imzalanmıştır.

### İlk açılışta istenen izinler
| İzin | Neden? | Vermezseniz |
|---|---|---|
| Bildirimler | İlaç ve randevu hatırlatmaları | Hatırlatma gelmez, uygulama çalışır |
| Konum (yalnızca kullanırken) | SOS ekranında konumunuzu bulmak ve paylaşmak | Konum paylaşımı yapılamaz |
| Telefon | SOS'ta 3 saniyelik geri sayımdan sonra 112'yi doğrudan aramak | Arama ekranı numara yazılı açılır, siz "ara"ya basarsınız |
| Mikrofon | Sesli komut ve sesli soru | Yazarak kullanırsınız |
| Kamera | Tahlil, reçete, cilt fotoğrafı çekmek | Galeriden seçersiniz |

> Sesli okuma (TTS) için telefonda Türkçe ses paketi kurulu olmalıdır: *Ayarlar → Sistem → Diller ve giriş → Metin okuma → Google Konuşma Hizmetleri → Türkçe*.

### Güncelleme
Yeni sürüm APK'sını aynı şekilde kurun; verileriniz korunur (aynı imza ile imzalandığı için).

### Kaldırma
*Ayarlar → Uygulamalar → Furkan Sağlık → Kaldır.* Tüm veriler telefondan silinir (bulut yedeği yoktur).

---

## 2. Windows kurulumu

**Gereksinim:** Windows 10 (1809+) veya Windows 11, 64 bit, yaklaşık 250 MB boş alan.

### Seçenek A — Kurulum paketi (önerilen)
1. `FurkanSaglik_Setup.exe` dosyasını çalıştırın.
2. Windows SmartScreen *"Windows bilgisayarınızı korudu"* uyarısı gösterebilir (uygulama ticari kod imzalama sertifikası ile imzalanmadığı için). **Ek bilgi → Yine de çalıştır** seçin.
3. Bilgilendirme metnini okuyup kabul edin, kurulum klasörünü seçin, **Kur**.
4. Başlat menüsünden veya masaüstü kısayolundan **FURKAN SAĞLIK MERKEZİ**'ni açın.

Kaldırma: *Ayarlar → Uygulamalar → FURKAN SAĞLIK MERKEZİ → Kaldır.* Kaldırıcı, kişisel verilerinizi silmek isteyip istemediğinizi ayrıca sorar.

### Seçenek B — Taşınabilir sürüm (kurulumsuz)
1. `FurkanSaglik_Windows_Portable.zip` dosyasına sağ tıklayın → **Tümünü ayıkla**.
2. Açılan **`FurkanSaglik_Portable`** klasöründeki **`FurkanSaglik.exe`** dosyasını çalıştırın.
3. Klasördeki diğer dosyaları (`.dll`, `data` klasörü) silmeyin; uygulama bunlara ihtiyaç duyar.

> Gerekli Visual C++ çalışma zamanı dosyaları paketle birlikte gelir. Yine de "VCRUNTIME140.dll bulunamadı" hatası alırsanız Microsoft Visual C++ Yeniden Dağıtılabilir paketini (x64) Microsoft'un resmî sitesinden kurun.

**Verilerin yeri (Windows):** `%APPDATA%\Furkan Baykal\FURKAN SAGLIK MERKEZI\` — taşınabilir sürüm de aynı yeri kullanır.

---

## 3. İlk kullanım

1. **İnternet kontrolü:** İlk açılışta internet bağlantısı gerekir. Bağlantı yoksa *"Lütfen internet bağlantınızı açın ve tekrar deneyin."* mesajı görünür. (Bu ekranda da 112'yi arama düğmesi vardır.)
2. **Kimlik:** ad, soyad, doğum tarihi (GG.AA.YYYY).
3. **Sağlık profili:** boy, kilo, kan grubu, kronik hastalıklar, alerjiler, kullandığınız ilaçlar, hedefleriniz. Tümü isteğe bağlıdır; sonradan *Profil* sekmesinden düzenlenebilir.
4. **Sonraki açılışlar:** yalnızca doğum tarihinizi girersiniz. Kilit ekranında **Acil Sağlık Kartı** düğmesi vardır (ayarlardan kapatılabilir).

## 4. Furkan AI'yı tam güçte kullanmak (isteğe bağlı, geliştirici için)

Fotoğraf/PDF analizi (tahlil OCR, reçete okuma, belge tanıma) için Furkan AI sunucusunun kurulmuş olması gerekir. Kurulum ücretsizdir ve yaklaşık 5 dakika sürer: [`cloudflare-worker/README.md`](../cloudflare-worker/README.md). Sunucu adresi `config/ai_config.json` dosyasına yazıldığında **tüm kullanıcıların uygulaması bir sonraki açılışta otomatik olarak** bu adresi kullanır; yeni APK gerekmez.

Sunucu yokken uygulama metin sorularını anonim yedek sağlayıcıyla yanıtlamaya çalışır.

## 5. Sorun giderme

| Sorun | Çözüm |
|---|---|
| "Furkan AI şu an kullanılamıyor" | İnternet bağlantınızı kontrol edin; ücretsiz sağlayıcıların dakikalık limiti dolmuş olabilir, 1 dakika sonra tekrar deneyin. |
| İlaç bildirimi gelmiyor (Android) | *Ayarlar → Uygulamalar → Furkan Sağlık → Pil → Kısıtlanmamış* yapın; bildirim izninin açık olduğundan emin olun. |
| Sesli okuma çalışmıyor | Türkçe TTS ses paketini kurun (yukarıya bakın). |
| Doğum tarihimi yanlış girdim, giremiyorum | Kayıtlı doğum tarihinizi deneyin. Hatırlamıyorsanız uygulama verisini temizlemek gerekir (*Ayarlar → Uygulamalar → Furkan Sağlık → Depolama → Verileri temizle*) — tüm kayıtlar silinir. |
| DICOM dosyası açılmıyor | Dosya JPEG 2000/JPEG-LS/RLE ile sıkıştırılmış olabilir. PACS/CD görüntüleyicisinden "sıkıştırmasız" dışa aktarın. |
