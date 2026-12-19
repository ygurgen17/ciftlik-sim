# Çiftlik Sim

2D çiftlik, hayvancılık ve işletme simülasyonu (Android). Godot 4.8 ile geliştiriliyor.

## İndir
Son APK: **Releases → en üstteki sürüm → `ciftlik-sim.apk`**
Oyun yeni sürüm çıkınca kendisi "Yeni sürüm var" uyarısı verir.

## Mimari
| Klasör | İçerik |
|---|---|
| `data/` | Oyun verileri ve denge ayarları (JSON) |
| `core/` | Saf oyun mantığı: durum, simülasyon, eylemler (multiplayer'da sunucuya taşınır) |
| `autoload/` | Global servisler: olaylar, veri, durum, zaman, kayıt, güncelleme |
| `scenes/` | Harita, oyuncu, ana sahne |
| `ui/` | Arayüz ve tema |
| `tests/` | Çekirdek testleri: `godot --headless -s res://tests/run_tests.gd` |

Her `main` push'unda GitHub Actions testleri çalıştırır, APK derler ve `v0.1.N` sürümü yayınlar.
İmza anahtarı repoda değil, Actions secret'larında durur (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`).

## Yol haritası
- [x] v0.1 Altyapı, köy, iş sistemi, ihtiyaçlar, market, uyku, kayıt, otomatik güncelleme
- [x] Arazi kiralama (Emlakçı, günlük/haftalık), genişletme
- [x] Tarım: temizle → sür → ek → sula → hasat, büyüme aşamaları, çürüme, XP/seviye, ambar, satış
- [ ] Pazar ve arz-talep
- [ ] Hava olayları, zararlılar
- [ ] Hayvancılık
- [ ] NPC işçiler
- [ ] Üretim tesisleri
- [ ] Banka ve kredi
- [ ] Deniz serası ve liman
- [ ] Güvenlik ve hırsızlık
- [ ] Multiplayer (Nakama)

## Harita yapısı
- **Köy Merkezi:** market, pansiyon, aşevi, iş panosu, park. Üstten görünüm (izometriğe geçecek).
- **Çiftlikler:** her biri ayrı, FarmVille tarzı izometrik harita (`data/farms.json`, `scenes/world/farm_map.gd`).
- Geçiş: Harita butonu veya köydeki "Çiftlikler" tabelası. Yolculuk oyun içi zaman alır.

## Tarla döngüsü (FarmVille / Hay Day / Komşu Çiftlik tarzı)
- Kendi arazinde sağdaki araç çubuğundan alet seç; karoya dokun veya parmağını sürükle.
- Sulanmayan ürün yarı hızda büyür; olgun ürün uzun süre toplanmazsa çürür.
- Oyun kapalıyken ürünler büyür (en fazla 1 oyun günü), oyuncunun açlığı/enerjisi değişmez.
- Tarla işleri enerji harcar; açlık/uyku/ekonomi sistemleri aynen devam eder.

## Tasarım kuralları
- Kediler satın alınamaz. Bazı günler sahipsiz bir kedi kendiliğinden bir tarlayı sahiplenir (tarla başına bir kedi).
- Kediler bazen köpekleri kovalar; sahiplendiği tarlaya giren köpeği hemen kovalar.
- Köpekler ileride satın alınabilecek (bekçi köpeği / güvenlik sistemi).
