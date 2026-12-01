<div align="center">

<img src="assets/images/app_icon_1024.png" width="96" alt="FURKAN SAĞLIK MERKEZİ logosu">

# FURKAN SAĞLIK MERKEZİ

**Kişisel sağlık yönetimi, yapay zekâ destekli sağlık asistanı, 3D anatomi ve tıp eğitimi — tek uygulamada.**

Android • Windows • Türkçe • Çevrimdışı veri • Hesap yok • Bulut yok

Geliştirici: **Furkan Baykal** · Sürüm **1.0.0** · Flutter 3.50 / Dart 3.14

</div>

> ⚕️ **Önemli:** Bu uygulama tanı koymaz, ilaç yazmaz ve doz değiştirmez. Bilgilendirme ve kişisel takip amaçlıdır. Acil durumda **112**'yi arayın.

---

## İçindekiler
1. [Ekran görüntüleri](#ekran-görüntüleri)
2. [Öne çıkan özellikler](#öne-çıkan-özellikler)
3. [Modüller](#modüller)
4. [Kurulum](#kurulum)
5. [Furkan AI nasıl çalışır?](#furkan-ai-nasıl-çalışır)
6. [Gizlilik ve güvenlik](#gizlilik-ve-güvenlik)
7. [Teknik mimari](#teknik-mimari)
8. [Kaynaktan derleme](#kaynaktan-derleme)
9. [Bilinen sınırlamalar](#bilinen-sınırlamalar)
10. [Lisanslar ve teşekkür](#lisanslar-ve-teşekkür)

## Ekran görüntüleri

Görüntüler uygulamanın gerçek ekranlarından, **sentetik demo verisiyle** otomatik üretilmiştir (`screenshots/screenshots_test.dart`).

| Giriş | Ana sayfa | Ölçümler | İlaçlar |
|:-:|:-:|:-:|:-:|
| <img src="docs/ekranlar/01_kilit.png" width="200"> | <img src="docs/ekranlar/02_ana_sayfa.png" width="200"> | <img src="docs/ekranlar/04_olcumler.png" width="200"> | <img src="docs/ekranlar/05_ilaclar.png" width="200"> |
| **3D Anatomi** | **Organ simülasyonu** | **Patoloji** | **İşlem simülatörü** |
| <img src="docs/ekranlar/07_anatomi.png" width="200"> | <img src="docs/ekranlar/08_organ_sim.png" width="200"> | <img src="docs/ekranlar/09_patoloji.png" width="200"> | <img src="docs/ekranlar/10_islem.png" width="200"> |
| **Tıp Akademisi** | **Acil sağlık kartı** | **SOS** | **Koyu tema** |
| <img src="docs/ekranlar/11_akademi.png" width="200"> | <img src="docs/ekranlar/12_acil_kart.png" width="200"> | <img src="docs/ekranlar/13_sos.png" width="200"> | <img src="docs/ekranlar/15_koyu_tema.png" width="200"> |

**Windows (geniş ekran):**

<img src="docs/ekranlar/17_masaustu.png" width="820">

## Öne çıkan özellikler

- 🏠 **Sağlık komuta merkezi:** günlük özet, önemli değişim uyarıları, bugünkü dozlar, trend grafikleri, yaklaşan kontroller, AI günlük değerlendirmesi.
- 🤖 **Furkan AI:** kullanıcıdan API anahtarı istemeyen, ücretsiz sağlayıcılar arasında otomatik geçiş yapan yapay zekâ; tıbbi güvenlik kuralları, kaynak doğrulama, acil/kriz algılama.
- 🧪 **Tahlil merkezi:** fotoğraf/PDF'ten OCR, kullanıcı onaylı değer kontrolü, referans dışı işaretleme, test bazında geçmiş grafikleri (~70 test kataloğu).
- 💊 **İlaç ve tedavi:** günlük hatırlatma bildirimleri, stok takibi, uyum geçmişi, alerji çapraz kontrolü, openFDA prospektüs bilgisi, AI etkileşim değerlendirmesi.
- 🧍 **3D insan anatomisi:** BodyParts3D veri setinden üretilmiş 10 sahne, Dart ile yazılmış yazılımsal 3D motor (döndürme, yakınlaştırma, röntgen modu, parça seçme).
- ❤️ **Organ simülasyonları:** kalp döngüsü (EKG senkronlu), solunum, sinir iletimi, böbrek süzme, sindirim yolculuğu — 3D model + 2D grafik + sesli anlatım.
- 🩻 **Radyoloji:** bağımlılıksız DICOM okuyucu (Implicit/Explicit VR, JPEG Baseline), kesit kaydırma, pencere/seviye, BT ön ayarları, rapor açıklama ve karşılaştırma.
- 🎓 **Tıp Akademisi:** 17 ders, sesli anlatım + altyazı + hız ayarı, mini sınavlar, kişisel öğrenme programı.
- 🆘 **Acil yardım:** 3 sn iptal edilebilir 112 araması (Android), konum + harita, acil kişilere SMS/WhatsApp, kilit ekranından erişilebilen acil sağlık kartı.
- 👵 **Yaşlı modu:** büyük yazı (1,3×), yüksek kontrast, sadeleştirilmiş ana ekran, sesli okuma.
- 🎙️ **Sesli kontrol:** "Tansiyonum 130'a 85", "su içtim", "ilacımı aldım" gibi Türkçe komutlar.
- 🇹🇷 **Türkiye standartları:** GG.AA.YYYY tarih, 24 saat, ondalık virgül, kg/cm/°C, TL, KETEM tarama programı.

## Modüller

| Kategori | Modüller |
|---|---|
| Kişisel sağlık | Sağlık Profili · Ölçümler ve Vitaller · Acil Sağlık Kartı |
| Yapay zekâ ve analiz | Furkan AI Asistan · Belirti Değerlendirme (vücut haritası) · Görsel Sağlık Analizi · Gelişim ve Analiz |
| Tedavi ve takip | Laboratuvar ve Tahlil · İlaç ve Tedavi · Koruyucu Sağlık ve Check-Up · Tıbbi Belge Kasası |
| Görüntüleme ve genetik | Radyoloji Merkezi · Genetik ve DNA |
| Yaşam tarzı | Beslenme · Fitness ve Spor · Uyku · Mental Sağlık · Furkan Sağlık Koçu |
| Eğitim ve 3D | 3D İnsan Anatomisi · Organ Simülasyonları · Hastalık ve Patoloji · Tıbbi İşlem Simülatörü · Tıp Akademisi |
| Uzmanlık modülleri (20) | Fizik Tedavi · Dermatoloji · Göz · Ağız-Diş · Alerji · Ağrı Takibi · Ameliyat Sonrası · Randevu Hazırlığı · Kulak-İşitme · Kalp-Damar · Nöroloji · Sindirim · Böbrek · Solunum · Endokrinoloji · Karaciğer · Hematoloji · Omurga-Duruş · Kemik Sağlığı · Üreme Sağlığı-Üroloji |
| Acil ve ayarlar | Acil Yardım (SOS) · Ayarlar ve Yaşlı Modu |

Uzmanlık modüllerindeki araçlardan bazıları: eGFR (CKD-EPI 2021), FIB-4, IPSS, Amsler ızgarası, frekans tonu taraması, tepki süresi testi, Bristol dışkı günlüğü, 20-20-20 ekran molası, kalsiyum ihtiyacı, döngü tahmini.

## Kurulum

Ayrıntılı ve resimli anlatım: **[docs/KURULUM_REHBERI.md](docs/KURULUM_REHBERI.md)**

| Platform | Dosya | Not |
|---|---|---|
| Android 7.0+ (tüm telefonlar) | `FurkanSaglik.apk` | Tek dosya; "Bilinmeyen kaynaklar" izni gerekir |
| Windows 10/11 (64 bit) — kurulum | `FurkanSaglik_Setup.exe` | Başlat menüsü ve masaüstü kısayolu oluşturur |
| Windows 10/11 — taşınabilir | `FurkanSaglik_Windows_Portable.zip` | Kurulum gerektirmez; klasörü açıp `FurkanSaglik.exe` çalıştırın |

İlk açılışta: internet kontrolü → veritabanı hazırlığı → ad, soyad, doğum tarihi → sağlık profili ve hedefler. Sonraki açılışlarda yalnızca **doğum tarihi** sorulur.

## Furkan AI nasıl çalışır?

```
Uygulama ──► Furkan AI sunucusu (Cloudflare Worker, sizin hesabınız)
             ├─► Google Gemini (ücretsiz katman)  — metin, görsel, PDF
             └─► Groq (ücretsiz katman)           — metin, görsel
         └─► Pollinations (anonim, anahtarsız)    — yalnızca metin, yedek
```

- **Uygulamada hiçbir API anahtarı yoktur** ve kullanıcıdan anahtar istenmez. Anahtarlar yalnızca Cloudflare "Secrets" içinde saklanır.
- Sunucu adresi bu depodaki [`config/ai_config.json`](config/ai_config.json) dosyasından okunur; yeni APK yayınlamadan değiştirilebilir.
- Bir sağlayıcı limit/hata verirse sıradakine geçilir. **Ücretli servise otomatik geçiş yoktur.** Hepsi kullanılamazsa kullanıcıya açık bir mesaj gösterilir; sahte yanıt üretilmez.
- Sunucu kurulumu (5 dakika, ücretsiz): **[cloudflare-worker/README.md](cloudflare-worker/README.md)**
- Sunucu adresi henüz tanımlı değilse uygulama yalnızca anonim yedek sağlayıcıyla **metin** sorularını yanıtlayabilir; fotoğraf/PDF analizi için sunucu gerekir.

**Tıbbi güvenlik kuralları:** tanı koymaz, reçete yazmaz, doz değiştirmez; acil belirtilerde 112'ye yönlendirir; kriz ifadelerini yerel olarak algılar; kaynak uydurmaz — verilen bağlantılar güvenilir alan listesi ve erişilebilirlik açısından kontrol edilir.

**Veri minimizasyonu:** AI'ya ad-soyad ve doğum tarihi gönderilmez; yalnızca 5 yıllık yaş aralığı ve kullanıcının izin verdiği özet sağlık bilgisi gönderilir. İlk kullanımda açık onay alınır, ayarlardan kapatılabilir.

## Gizlilik ve güvenlik

- Tüm veriler **yalnızca cihazdaki SQLite veritabanında** tutulur. Hesap, bulut, senkronizasyon ve yedekleme yoktur.
- Veritabanı **uygulama düzeyinde şifrelenmemiştir.** Android'de uygulamanın özel alanında (cihaz şifrelemesi ile korunur), Windows'ta kullanıcının `%APPDATA%` klasöründe saklanır.
- Doğum tarihi ile giriş **güçlü bir kimlik doğrulama değildir**; yalnızca meraklı bakışlara karşı basit bir engeldir.
- Ayarlar → "Tüm verilerimi sil" ile tek dokunuşta (onaylı) tüm veriler ve dosyalar silinir.
- Günlük kayıtlarına sağlık verisi yazılmaz.

Ayrıntılar: **[docs/GUVENLIK.md](docs/GUVENLIK.md)**

## Teknik mimari

- **Flutter / Dart**, Provider (ChangeNotifier) durum yönetimi, katmanlı yapı: `core/` (veritabanı, servisler, AI, tema, bileşenler) · `features/` (modüller) · `data/` (kataloglar, içerik).
- **SQLite** (Android: sqflite, Windows: sqflite_common_ffi), 32 tablo, işlemsel kayıtlar.
- **Yazılımsal 3D motor:** köşe dönüşümü, Lambert/Blinn ışıklandırma, kova sıralı ressam algoritması, `Canvas.drawVertices`, dokunma testi — GPU eklentisi gerektirmez.
- **DICOM ayrıştırıcı:** Part 10 başlık, dizi atlama, rescale, çok kare, JPEG Baseline.
- **CI/CD:** GitHub Actions — analiz + test, Windows derlemesi, Inno Setup kurulum paketi, taşınabilir zip, Android APK.

Ayrıntılar: **[docs/MIMARI.md](docs/MIMARI.md)** · Test raporu: **[docs/TEST_RAPORU.md](docs/TEST_RAPORU.md)** · Sürüm notları: **[CHANGELOG.md](CHANGELOG.md)**

## Kaynaktan derleme

```bash
flutter pub get
flutter analyze
flutter test                       # 78 birim testi
flutter build apk --release --split-per-abi
flutter build windows --release    # Windows makinede
```

Android imzalama için `android/key.properties` dosyası gerekir (depoda yoktur). Ayrıntılar: [docs/GELISTIRME_NOTLARI.md](docs/GELISTIRME_NOTLARI.md).

## Bilinen sınırlamalar

- Uygulama bir tıbbi cihaz değildir; ölçüm cihazlarıyla otomatik bağlantı (Bluetooth) yoktur, değerler elle girilir.
- Gerçek cihaz testleri geliştirici tarafından yapılmalıdır; otomatik testler birim ve widget düzeyindedir.
- Windows'ta telefon araması ve SMS yoktur; kamera yerine dosya seçici kullanılır.
- Video analizi desteklenmez. DICOM'da JPEG 2000, JPEG-LS ve RLE sıkıştırmaları desteklenmez (açık mesajla bildirilir).
- Akciğer yüzeyi bronş ağacından hesaplanmış yaklaşık bir zarftır; omurilik ve çevresel sinirler veri setinde olmadığından şematiktir.
- 112'ye otomatik konum gönderilmez (resmî entegrasyon yoktur).

## Lisanslar ve teşekkür

- 3D anatomi modelleri: **BodyParts3D**, © The Database Center for Life Science — [CC BY-SA 2.1 JP](https://creativecommons.org/licenses/by-sa/2.1/jp/). Uygulama için sadeleştirilmiş ve renklendirilmiştir (`tools/build_anatomy.py`).
- Yazı tipi: **Inter** — SIL Open Font License 1.1.
- Harita: © **OpenStreetMap** katkıcıları (ODbL).
- İlaç bilgisi: **openFDA** (ABD Gıda ve İlaç Dairesi açık verisi).
- Tıbbi içerikte kullanılan kaynaklar her ekranda bağlantı ve erişim tarihiyle gösterilir.

Ayrıntılar: [docs/UCUNCU_TARAF.md](docs/UCUNCU_TARAF.md)

---
<div align="center">© 2026 Furkan Baykal · FURKAN SAĞLIK MERKEZİ</div>

---

## 🔒 Kaynak kod ve lisans

Bu depo projenin **vitrin sürümüdür**. Arayüz katmanı, belgeler, ekran görüntüleri ve proje iskeleti paylaşılmıştır;
uygulamanın **çekirdek kodu** (iş mantığı, servisler, veri katmanı, algoritmalar ve testler) kapalı kaynaktır ve bu depoda yer almaz.

**© 2026 Furkan Baykal — Tüm hakları saklıdır.** İzinsiz kopyalama, dağıtım ve kullanım yasaktır ([LICENSE](LICENSE)).
Kodun tamamına erişim, kullanım izni veya iş birliği için [GitHub profilim](https://github.com/furkantr1923) üzerinden iletişime geçebilirsiniz.
