# Test ve Kalite Raporu — Sürüm 1.0.0

**Tarih:** 30.11.2026 · **Ortam:** Flutter 3.50.1 / Dart 3.14.0, Linux (birim testleri), GitHub Actions `ubuntu-latest` + `windows-latest`

## 1. Özet

| Kontrol | Sonuç |
|---|---|
| Statik analiz (`flutter analyze`, flutter_lints) | ✅ 0 sorun |
| Birim ve widget testleri (`flutter test`) | ✅ **78 / 78 geçti** |
| Android sürüm derlemesi (arm64 + armv7, imzalı) | ✅ 36,4 MB / 35,3 MB |
| Windows sürüm derlemesi + Inno Setup + taşınabilir zip | ✅ GitHub Actions `windows-latest` |
| Furkan AI sunucusu senaryo testleri (`node test_worker.mjs`) | ✅ 5 / 5 |
| Anonim yedek AI (Pollinations) canlı deneme | ✅ Türkçe yanıt alındı (30.11.2026) |
| Ekran görüntüsü üretimi (18 ekran, telefon + masaüstü, açık/koyu/yaşlı modu) | ✅ Çökme / yerleşim hatası yok |
| Tıbbi kaynak bağlantıları (otomatik HTTP kontrolü) | ✅ 95 erişilebilir · ⚠️ 9 bot korumalı (aşağıda) |

## 2. Otomatik testler

| Dosya | Test | Kapsam |
|---|---:|---|
| `tr_format_test.dart` | 9 | GG.AA.YYYY ayrıştırma/biçimleme, geçersiz tarih reddi, ondalık virgül, TL, Türkçe büyük harf, aksan duyarsız arama, yaş hesabı |
| `database_test.dart` | 9 | Türkçe karakter kalıcılığı, uygulama yeniden açılınca verinin korunması, ölçüm aralıkları, tahlil raporu + geçmiş, doz kaydında stok düşme/geri alma, alerji sınıf uyarısı, su takibi, **tam veri silme**, uzmanlık kayıtları |
| `lab_and_metrics_test.dart` | 10 | Laboratuvarın kendi referansına göre işaretleme, test adı eşleme, BMI/DSÖ sınıfı, ESC/ESH tansiyon sınıfı, kırmızı bayrak belirtilerinin acil sayılması, hafif belirtinin acil sayılmaması |
| `ai_service_test.dart` | 6 | Sunucu 429 → yedek sağlayıcıya geçiş, ek dosya desteklenmiyorsa açık hata, **tüm sağlayıcılar kapalıyken sahte yanıt üretilmemesi**, JSON çıkarma, yerel kriz/acil algılama, kaynak doğrulayıcı |
| `voice_parser_test.dart` | 9 | "Tansiyonum 130'a 85", ondalıklı kilo, "ilaçlarımı aldım" (onay ister), "son üç ay" → 90 gün, modül açma, su, tanınmayan cümle → AI |
| `anatomy_engine_test.dart` | 12 | 10 3D sahnenin ayrıştırılması ve geometri geçerliliği, yazılımsal çizim + dokunma testi, bozuk dosya reddi |
| `dicom_and_calculators_test.dart` | 12 | DICOM: Explicit VR 16 bit işaretli + rescale + dizi atlama, Implicit VR 8 bit çok kare, JPEG Baseline, **desteklenmeyen JPEG 2000'in adıyla bildirilmesi**, DICOM olmayan dosya · eGFR CKD-EPI 2021, FIB-4, IPSS, döngü tahmini · KETEM tarama yaş/aralık kuralları |
| `education_test.dart` | 11 | 17 dersin bütünlüğü (bölüm, sınav, kaynak, doğru cevap aralığı), kişisel program, kalp evresi/EKG tepe noktası, solunum hacmi, aksiyon potansiyeli, patoloji evreleri, ADA şeker eşikleri, işlem adımları |

DICOM test dosyaları `tools/make_test_dicom.py` ile pydicom kullanılarak **sentetik** olarak üretilmiştir; hasta verisi içermez.

## 3. Klinik kurallar ve doğrulanan kaynaklar

| Kural | Uygulamadaki karşılığı | Kaynak |
|---|---|---|
| Mamografi 40–69 yaş, 2 yılda bir | `PreventiveLogic` | T.C. Sağlık Bakanlığı KETEM |
| Serviks HPV 30–65 yaş, 5 yılda bir | `PreventiveLogic` | T.C. Sağlık Bakanlığı KETEM |
| Gaitada gizli kan 50–70 yaş, 2 yılda bir | `PreventiveLogic` | T.C. Sağlık Bakanlığı KETEM |
| Hipertansiyon ≥140/90 (muayenehane) | `Metrics.bpClass` | ESC 2024 |
| BMI sınıfları | `Metrics.bmiClass` | DSÖ |
| Prediyabet/diyabet eşikleri | Akademi, patoloji | ADA |
| eGFR (ırk katsayısız) | `Calculators.egfrCkdEpi2021` | CKD-EPI 2021 |
| TYD: 100–120/dk, 5–6 cm | Akademi | ERC 2021 |

## 4. Kaynak bağlantısı denetimi

Uygulamadaki 111 bağlantının tamamı 30.11.2026'da otomatik HTTP isteğiyle denetlendi.
- **95** bağlantı `200 OK`.
- **9** bağlantı bot korumasıyla otomatik isteği reddetti (`403/429`): cdc.gov (6), niams.nih.gov, cpr.heart.org, diabetesjournals.org, pubmed (oran sınırı). Bunlar resmî kurum adresleridir; tarayıcıdan elle doğrulanmaları önerilir.
- Erişilemeyen 3 bağlantı (NHS yara enfeksiyonu, ERC eski alan adı, AASM PDF) **güvenilir alternatiflerle değiştirildi**.
- Kalan 7 adres kaynak değil, teknik uç noktadır (bağlantı kontrolü, openFDA API, WhatsApp, örnek sunucu adresi).

## 5. Elle yapılan görsel kontroller (ekran görüntüleri üzerinden)
- Telefon (412×915), masaüstü (1440×900), koyu tema, yaşlı modu (1,3× yazı + yüksek kontrast).
- **Bulunan ve düzeltilen hatalar:**
  - Masaüstü kenar çubuğunda `ListTile` mürekkep efektinin görünmemesi (Material sarmalayıcı eklendi).
  - Yaşlı modunda özet kartındaki değerlerin birbirine değmesi (boşluk eklendi).
  - Simülasyon grafiğinde başlık ile evre etiketinin çakışması.

## 6. Test edilemeyenler (dürüst beyan)
| Konu | Neden | Öneri |
|---|---|---|
| Gerçek Android cihazda uçtan uca kullanım | Geliştirme ortamında fiziksel cihaz/emülatör yok | Kurulumdan sonra kontrol listesi: bildirim, 112 geri sayımı (iptal ederek), konum, kamera, TTS |
| Windows'ta uygulamanın çalıştırılması | Derleme CI'da yapıldı; arayüz testi yapılamadı | Setup ve portable sürümü açıp ana akışı deneyin |
| Gemini/Groq ile gerçek yanıt | Worker anahtarları sizin Cloudflare hesabınızda tanımlanacak | `cloudflare-worker/README.md` adımlarından sonra `/health` ve uygulamadan bir tahlil fotoğrafı deneyin |
| Bildirimin tam saatinde gelmesi | Kesin alarm izni istenmediğinden Android birkaç dakika kaydırabilir | Pil optimizasyonunu kapatın |
| Sesli tanıma doğruluğu | Cihazın konuşma motoruna bağlı | — |

## 7. Performans notları
- 3D sahneler 25–60 bin üçgen; orta seviye telefonda yazılımsal çizimle akıcı döndürme hedeflenmiştir (gerçek cihaz ölçümü yapılmalı).
- DICOM ayrıştırma ayrı izolatta yapılır; arayüz donmaz.
- APK boyutu: arm64 36,4 MB (3D modeller ~5,5 MB, yazı tipleri ~1,5 MB).
