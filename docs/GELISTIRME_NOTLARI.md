# Geliştirme Notları

## Gereksinimler
- Flutter 3.50.x (Dart 3.14), Android SDK (platform 36/37, build-tools 36), JDK 17
- Windows derlemesi için: Visual Studio 2022 "Desktop development with C++", Inno Setup 6

## Klasör yapısı
```
lib/
  main.dart, app.dart
  core/        db · ai · services · state · theme · format · widgets
  features/    her modül kendi klasöründe (home, vitals, meds, lab, ai, anatomy, radiology, …)
  data/        kataloglar ve eğitim içerikleri (saf Dart)
assets/        anatomy (.f3d), images, fonts (Inter)
test/          birim testleri + fixtures (sentetik DICOM)
screenshots/   ekran görüntüsü üretim testi (CI'da çalışmaz)
tools/         build_anatomy.py, preview_f3d.py, make_icons.py, make_test_dicom.py
cloudflare-worker/  Furkan AI sunucusu
installer/     Inno Setup betiği ve bilgilendirme metni
config/        ai_config.json (uzaktan yapılandırma)
docs/          belgeler ve ekran görüntüleri
```

## Komutlar
```bash
flutter pub get
flutter analyze
flutter test
flutter test screenshots/screenshots_test.dart --update-goldens   # ekran görüntüleri → screenshots/out
flutter build apk --release --split-per-abi --target-platform android-arm64,android-arm
flutter build windows --release
```

## Android imzalama
`android/key.properties` (depoya eklenmez):
```
storePassword=...
keyPassword=...
keyAlias=furkansaglik
storeFile=/tam/yol/furkansaglik-release.jks
```
Dosya yoksa sürüm derlemesi hata ayıklama anahtarıyla imzalanır (yalnızca test için). **Anahtar dosyasını kaybetmeyin:** aynı uygulamanın güncellemeleri yalnızca aynı anahtarla kurulabilir.

## 3D modelleri yeniden üretmek
```bash
pip install trimesh fast-simplification numpy
python tools/build_anatomy.py   # BodyParts3D isa_BP3D_4.0 OBJ klasörü gerekir
```

## Yeni modül eklemek
1. `lib/features/<modul>/` altında ekranı yazın (`ModuleScaffold` kullanın).
2. `lib/features/registry.dart` içinde `ModuleDef` ekleyin (anahtar, başlık, kategori, anahtar kelimeler).
3. Veri gerekiyorsa `specialty_entries` genel tablosunu (`repo.addEntry`) veya yeni tablo + göç kullanın.
4. Saf mantığı ayrı sınıfa koyup `test/` altında test edin.

## Kod kuralları
- Tüm kullanıcı metinleri Türkçe; tarih/sayı biçimi yalnızca `TrFormat` ile.
- Tıbbi içerikte her bilgi `SourceRef` ile kaynak gösterir.
- AI çağrıları yalnızca `HealthAi` üzerinden (güvenlik istemi ve veri minimizasyonu için).
- Günlüklere kullanıcı verisi yazılmaz.
