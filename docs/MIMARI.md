# Teknik Mimari — FURKAN SAĞLIK MERKEZİ

## 1. Genel bakış

```
┌──────────────────────────── Flutter uygulaması (Android / Windows) ────────────────────────────┐
│  features/  (25 ana modül + 20 uzmanlık modülü)                                                │
│     home · vitals · meds · lab · ai · symptoms · anatomy · simulation · radiology · academy … │
│        │ Provider (AppState, Services, TtsService, SttService)                                 │
│  core/                                                                                         │
│     db/        AppDatabase (SQLite, 32 tablo) · HealthRepository · modeller                    │
│     ai/        AiService (sağlayıcı zinciri) · HealthAi (güvenlik kuralları) · RemoteConfig   │
│     services/  bildirim · konuşma (TTS/STT) · dosya · PDF · konum · bağlantı                  │
│     widgets/   ortak arayüz bileşenleri · grafikler · AI kartları · sesli anlatım             │
│     theme/     lacivert-turkuaz tema · yüksek kontrast · koyu tema                            │
│     format/    TrFormat (GG.AA.YYYY, 24 saat, ondalık virgül, Türkçe katlama)                 │
│  data/         tahlil kataloğu · belirti kataloğu · besin veritabanı · egzersizler ·          │
│                uzmanlık tanımları · hesaplayıcılar · akademi içerikleri · anatomi bilgisi      │
│  assets/anatomy/*.f3d  (10 sahne, ~5,5 MB, BodyParts3D)                                        │
└────────────────────────────────────────────────────────────────────────────────────────────────┘
          │ HTTPS (yalnızca kullanıcı onayıyla, minimum veri)
          ▼
 Cloudflare Worker ──► Gemini ──► Groq            Pollinations (anonim yedek, yalnızca metin)
 raw.githubusercontent.com/.../config/ai_config.json   (uzaktan yapılandırma, gizli bilgi içermez)
 api.fda.gov (prospektüs) · tile.openstreetmap.org (harita)
```

## 2. Katmanlar

| Katman | Sorumluluk | Örnek |
|---|---|---|
| Sunum (`features/`) | Ekranlar, kullanıcı etkileşimi | `MedsScreen`, `LabEditScreen`, `OrganSimScreen` |
| Durum | Uygulama geneli durum, tema, yaşlı modu, AI onayı | `AppState` (ChangeNotifier) |
| Servis | Platform yetenekleri ve dış servisler | `NotificationService`, `AiService`, `FileService` |
| Veri erişimi | SQL sorguları, işlemler | `HealthRepository` |
| Kalıcılık | SQLite dosyası + dosya kasası | `AppDatabase` |

Bağımlılıklar tek yönlüdür: `features → core → (sqflite, http, eklentiler)`. Saf iş mantığı (hesaplayıcılar, sınıflandırmalar, simülasyon matematiği, DICOM ayrıştırıcı, sesli komut ayrıştırıcı) UI'dan bağımsız sınıflardadır ve birim testleriyle doğrulanır.

## 3. Başlangıç akışı

```
main() → FurkanSaglikApp → StartupFlow
   1. Logo animasyonu
   2. İnternet kontrolü (generate_204 uçları)   ✗ → "Lütfen internet bağlantınızı açın ve tekrar deneyin." + 112 düğmesi
   3. Veritabanı açılışı / şema oluşturma        ✗ → açık hata mesajı + tekrar dene
   4. AppState.load(), Services.create(), RemoteConfig (arka planda)
→ PostStartupRouter
   profil yok  → OnboardingScreen (6 sayfa)
   profil var  → LockScreen (doğum tarihi) → HomeShell
```

## 4. Veritabanı

SQLite, tek dosya (`furkan_saglik.db`). Android'de `sqflite`, Windows'ta `sqflite_common_ffi` (sqlite3.dll paketle birlikte gelir).

Başlıca tablolar: `profile` (tek satır), `settings`, `conditions` (kronik/alerji/ameliyat/aile/geçmiş), `vaccines`, `measurements` (tür + değer + ikinci değer — tansiyon), `lab_reports` + `lab_results`, `medications` + `med_logs` (benzersiz ilaç+zaman), `food_log`, `water_log`, `workouts` + `workout_sets`, `sleep_logs`, `mood_logs`, `symptom_assessments`, `screenings`, `documents`, `imaging_studies`, `genetic_reports`, `health_photos`, `emergency_contacts`, `appointments`, `ai_conversations` + `ai_messages` + `ai_memory`, `goals`, `task_done`, `badges`, `academy_progress`, `specialty_entries` (20 uzmanlık modülü için JSON tabanlı genel kayıt).

- Tarihler ISO 8601 metin, ölçüler SI/Türkiye birimleri.
- Çok adımlı kayıtlar (tahlil raporu + sonuçları, antrenman + setler) `transaction` içinde yazılır.
- Doz kaydı stoktan **tek kez** düşer; geri alma stoğu iade eder.
- `wipeAll()` tüm tabloları boşaltır ve dosya kasasını siler.

## 5. Yapay zekâ katmanı

- `AiService.complete(AiRequest)` sağlayıcıları sırayla dener: `FurkanProxyProvider` → `PollinationsProvider`. Hata alan sağlayıcı kısa süre "soğumaya" alınır.
- `AiException.userMessage` her zaman Türkçe ve anlaşılırdır (çevrimdışı, limit, sunucu yok, ek desteklenmiyor…).
- `HealthAi` her isteğe güvenlik sistem istemini ekler: tanı/reçete/doz yok, acilde 112, kaynak uydurma yok, belirsizlikte "bilmiyorum".
- Bağlam: yaş **5 yıllık aralık** olarak, cinsiyet, kronik hastalık ve alerji adları, ilaç adları, son ölçüm özetleri (kullanıcı "geçmişimi kullan" ayarını kapatırsa gönderilmez). **Ad, soyad, doğum tarihi gönderilmez.**
- `detectCrisis` / `detectEmergency`: AI'ya gitmeden önce yerel anahtar kelime algılama; kriz ve acil kartları anında gösterilir.
- `SourceVerifier`: yanıttaki bağlantıları güvenilir alan listesiyle karşılaştırır ve erişilebilirliğini kontrol eder.

## 6. 3D anatomi hattı

1. `tools/build_anatomy.py`: BodyParts3D OBJ dosyaları → trimesh ile köşe birleştirme → `fast_simplification` ile seyreltme → parça gruplama/renklendirme → `.f3d` ikili biçim (int16 nicelenmiş konum, int8 normal, uint16 indeks).
2. `Scene3D.parse`: ikili dosyayı belleğe alır, parça merkezlerini hesaplar.
3. `SoftwareRenderer.paint`: her karede köşe dönüşümü (yaw/pitch/zoom/pan), Lambert + Blinn-Phong ışıklandırma, 4096 kovalı derinlik sıralaması, `Canvas.drawVertices` ile tek çağrıda çizim. Saydam/hayalet parçalar için arka yüz eleme.
4. `ViewController`: vurgulama, gizleme, röntgen modu, otomatik dönüş; simülasyonlar için `partScale` / `partTint` geri çağrıları (organ kasılması, renk dalgaları).
5. Dokunma testi: ekran koordinatındaki en öndeki üçgenin parçası seçilir.

## 7. Radyoloji (DICOM)

`DicomParser` (bağımlılıksız): Part 10 önsöz/`DICM`, meta grup (0002) Explicit LE, aktarım sözdizimi seçimi, tanımsız uzunluklu dizilerin atlanması, 8/16/32 bit işaretli/işaretsiz pikseller, `RescaleSlope/Intercept`, çok kareli görüntüler, `MONOCHROME1` ters çevirme, RGB (planar/interleaved), kapsüllenmiş JPEG Baseline (image paketi). Desteklenmeyen sözdizimleri adıyla bildirilir. Ayrıştırma `compute()` ile ayrı izolatta yapılır.

## 8. Bildirimler

`flutter_local_notifications` + `timezone`: her ilaç saati için günlük tekrarlayan bildirim (`DateTimeComponents.time`), kimlik `100000 + ilaçId×24 + saatSırası`. Android 13+ bildirim izni istenir; kesin alarm izni istenmez (yaklaşık zamanlama). Windows'ta yerel Windows bildirimleri.

## 9. Acil durum (SOS)

Android: `MethodChannel("furkansaglik/phone")` → `Intent.ACTION_CALL tel:112` (CALL_PHONE izni yoksa `ACTION_DIAL`). 3 saniyelik iptal edilebilir geri sayım. Konum: `geolocator` (yüksek doğruluk, zaman aşımı, açık hata mesajları), harita: `flutter_map` + OSM. SMS/WhatsApp: `url_launcher` ile hazır mesaj; gönderimi kullanıcı yapar.

## 10. Derleme ve dağıtım

- **Android:** compileSdk 37, minSdk 24, core library desugaring, sürüm imzası (`key.properties`, depoda değil), ABI'ye göre bölünmüş APK'lar.
- **Windows:** GitHub Actions `windows-latest` → `flutter build windows --release` → Inno Setup 6 (Türkçe, `[Code]` ile veri silme sorusu) + taşınabilir zip.
- **CI işleri:** analiz + testler · Windows paketleri · Android doğrulama derlemesi.
