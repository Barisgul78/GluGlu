# Mekan Temizliği, Rehber Sekmesi → Mekanlar Sekmesi, Yeni Anasayfa Düzeni

## Amaç
Yeni bir mekan sayfası tasarlanacağı için anasayfadaki "Yakınındaki Mekanlar" (sahte harita, liste, boş durum) ve eski mekan ekranları (liste + tek-marker harita) projeden tamamen kaldırılır. Alt çubuktaki Rehber sekmesinin yerine şimdilik boş bir Mekanlar sekmesi gelir. Rehber içeriği silinmez; Rehber ekranı anasayfadan açılan tam ekran bir rota olur.

## Kararlar
- Anasayfa sırası: Selamlama → Günün İpucu → GluGu AI → Popüler Konular. Günün İpucu ve Popüler Konular "Tümü →" bağlantıları `/rehber` rotasını açar.
- `/rehber`: `rootNavigatorKey` ile tam ekran, geri düğmeli. Rehber içeriği (`rehber_bilgileri`, `RehberService`) değişmez.
- Mekanlar sekmesi: başlık + tek satır Türkçe açıklama. İçerik/tasarım sonraki iş.
- Harita/konum paketleri (`flutter_map`, `latlong2`, `geolocator`), `LocationService` ve Android konum izinleri silinir (kullanıcı onaylı).
- `Paginated<T>` yalnız silinen servis tarafından kullanıldığı için silinir.

## Breaking
- Rehber sekmesi kalkar; Rehber anasayfadan açılır.
- `/venues/map` ve eski mekan listesi kalkar; anasayfada mekan bölümü yok.
- Android'de konum izinleri kalkar; yeni sayfa konum isterse paket ve izin yeniden eklenir.

## Kapsam Dışı
`firestore.rules`, `mekanlar` koleksiyonu ve `kMekanlarCollection`, `StatsService` / Profil "Keşfedilen mekan" sayacı, onboarding metni, Favoriler > Mekanlar boş durumu, `rehber_bilgileri` verisi, yeni mekan sayfası tasarımı, AI chat, App Check, `main.dart`, `AuthService`, tema.

## Doğrulama
`flutter analyze` + kalıntı taraması (venue, flutter_map, latlong2, geolocator, LocationService, Paginated, onTabChange). Manuel smoke:
1. Alt çubuk: Anasayfa · Ara · Mekanlar · Favoriler · Profil; Mekanlar sekmesi tek satır açıklama gösterir.
2. Anasayfa: Selamlama → Günün İpucu → GluGu AI → Popüler Konular; harita/mekan listesi yok.
3. "Tümü →" → Rehber tam ekran açılır, geri düğmesi anasayfaya döner.
4. Rehber → konu → liste → detay → geri zinciri çalışır.
5. GluGu AI kartı sohbeti açar.
6. Açılışta konum izni sorulmaz.
7. Favoriler > Mekanlar ve Profil istatistikleri eskisi gibi açılır.
