# İlerleme Kaydı (8 Aşamalı Plan)

| # | Aşama | Durum | Çıktılar |
|---|---|---|---|
| 1 | Analiz ve mimari | ✅ Tamamlandı | Modül listesi, veri modeli (32 tablo), AI mimarisi kararı (Worker + anonim yedek), platform kararları |
| 2 | Temel altyapı | ✅ Tamamlandı | Proje iskeleti, tema, Türkçe biçimlendirme, veritabanı, depo katmanı, servisler, CI |
| 3 | Başlangıç akışı ve ana ekran | ✅ Tamamlandı | Açılış, internet/DB kontrolü, ilk kurulum, kilit ekranı, komuta merkezi, modül kataloğu, arama |
| 4 | Kişisel sağlık ve tedavi modülleri | ✅ Tamamlandı | Profil, ölçümler, tahlil, ilaç, koruyucu sağlık, belge kasası, belirti değerlendirme, görsel analiz |
| 5 | Yaşam tarzı, AI ve uzmanlık modülleri | ✅ Tamamlandı | Beslenme, fitness, uyku, mental sağlık, koç, analiz, Furkan AI, 20 uzmanlık modülü |
| 6 | 3D, görüntüleme ve eğitim | ✅ Tamamlandı | 3D motor + 10 sahne, organ simülasyonları, patoloji, işlem simülatörü, akademi, radyoloji (DICOM), genetik |
| 7 | Acil durum, erişilebilirlik, ses | ✅ Tamamlandı | SOS, acil kart, yaşlı modu, TTS/STT, sesli komut ayrıştırıcı |
| 8 | Test, paketleme, belgeler | ✅ Tamamlandı | 78 test, imzalı APK, Windows Setup + Portable, README, kurulum rehberi, mimari, güvenlik, test raporu, sunum |

## Önemli kararlar
- **AI:** Kullanıcıdan anahtar istemek ve uygulamaya anahtar gömmek yasak olduğundan anahtarlar Cloudflare Worker gizlerinde tutulur; Worker adresi GitHub'daki yapılandırma dosyasından okunur.
- **3D:** Lisanslı, ücretsiz ve gerçek anatomik veri için BodyParts3D (CC BY-SA) seçildi; GPU eklentisi bağımlılığı olmadan her iki platformda çalışması için yazılımsal 3D motor yazıldı.
- **SOS:** 112 araması 3 saniyelik iptal edilebilir geri sayımla; SMS/WhatsApp mesajlarını kullanıcı gönderir (otomatik gönderim iddiası yok).
- **Veri:** Hesap/bulut/yedek yok; şifreleme yapılmadığı açıkça belgelendi.

## Sonraki sürüm için öneriler
- SQLCipher ile veritabanı şifreleme.
- Bluetooth tansiyon/şeker ölçerlerden otomatik veri alma (Health Connect).
- JPEG 2000 DICOM desteği.
- İsteğe bağlı şifreli yerel yedek dosyası (dışa/içe aktar).
