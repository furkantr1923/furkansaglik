# Sürüm Notları

## 1.0.0 — 30.11.2026 (ilk sürüm)

### Uygulama
- Başlangıç akışı: logo animasyonu, internet ve veritabanı kontrolü, 6 adımlı ilk kurulum, doğum tarihiyle giriş.
- Sağlık komuta merkezi (ana sayfa), modül kataloğu ve arama, sesli komut.
- 25 ana modül ve 20 uzmanlık modülü (bkz. README).
- Furkan AI: Cloudflare Worker (Gemini → Groq) + anonim yedek, tıbbi güvenlik kuralları, kaynak doğrulama, sağlık hafızası.
- Tahlil OCR'ı (kullanıcı onaylı), ilaç hatırlatma ve stok, koruyucu sağlık takvimi (KETEM), belge kasası.
- 3D anatomi (10 sahne, BodyParts3D), organ simülasyonları, patoloji karşılaştırmaları, işlem simülatörü, Tıp Akademisi (17 ders).
- Radyoloji: DICOM görüntüleyici. Genetik rapor arşivi.
- SOS: 112 geri sayımı, konum, harita, SMS/WhatsApp; kilit ekranından acil kart.
- Açık / koyu / sistem teması, yaşlı modu, PDF rapor dışa aktarımı.

### Platformlar
- Android 7.0+ (arm64, armv7) — imzalı APK.
- Windows 10/11 x64 — Inno Setup kurulumu ve taşınabilir zip.

### Bilinen sınırlamalar
- Veritabanı uygulama düzeyinde şifreli değildir.
- DICOM: JPEG 2000 / JPEG-LS / RLE desteklenmez.
- Video analizi yoktur. Windows'ta arama/SMS yoktur.
