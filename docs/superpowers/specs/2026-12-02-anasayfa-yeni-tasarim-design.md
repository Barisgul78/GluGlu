# Anasayfa Yeni Tasarım — Tasarım Spec'i

## Amaç
Anasayfayı sadeleştirmek: arama kalkar, Günün İpucu Rehber soru kartlarıyla beslenir, Popüler Konular gerçek Rehber konularına bağlanır, GluGu AI kartı (şimdilik hardcoded) eklenir.

## Sıra
Selamlama → Yakınındaki Mekanlar (harita ve liste ayrı kartlar) → GluGu AI kartı → Günün İpucu → Popüler Konular.

## Kararlar
- Anasayfadaki arama alanı ve tüm artıkları silinir (`flutter_typeahead` bağımlılığı dahil). Arama yalnızca Arama sekmesinde.
- Günün İpucu: `RehberService.fetchAll()` ile `rehber_bilgileri` tek sorguda çekilir (`where` yok). Tarihten (yyyyMMdd) tohumlanan `Random` ile id'ye göre sıralı liste karıştırılır, ilk 4 gösterilir → gün içinde sabit, gün değişince değişir. Detay: mevcut `/tips/detay` rotası.
- Popüler Konular: `colyak-nedir`, `yeni-tani`, `mutfak-capraz-bulasma`, `etiket-okuma`. Tıklama: `/tips` + `{topicId, title}` (Rehber ile aynı). Sahte makale sayıları kalkar, yerine gerçek soru sayısı gelir (aşağıda).
- Konu tanımları `RehberTopic` / `kRehberTopics` (tips/data/models) altında tek yerde; Rehber ekranı ve Anasayfa aynı kaynağı kullanır.
- GluGu AI kartı: sohbet görünümlü (ikon + başlık, "Merhaba <ad>!" balonu, 2 öneri çipi, sahte mesaj alanı + gönder butonu, uyarı). Hepsi hardcoded; çip/alan/buton "çok yakında" snackbar'ı gösterir. Gerçek TextField yok.
- Günün İpucu görünümü: büyük dikey kart (180px görsel + sol altta kategori rozeti, başlık, özet, tarih) + `PageView` (340px) ve nokta göstergesi. Kompakt 72px kart denendi, eski büyük karta dönüldü.
- Popüler Konular kartında alt satır, `fetchAll` sonucundan türetilen gerçek soru sayısı ("N soru"); veri yoksa gizlenir.

## Breaking
- Anasayfada arama yok.
- Günün Bilgisi (`/tips`, TipsService) listesine Anasayfa'dan link kalkar; rota ve favoriler akışı değişmez.

## Kapsam Dışı
Gerçek AI chat (`firebase_ai`), tıklanma istatistiğine göre konu seçimi, Haftanın Markası, koyu tema, TipsService'in Firestore'a taşınması, boş Rehber konularının doldurulması.

## Doğrulama
`flutter analyze` 0 issue + manuel smoke: Anasayfa'da arama yok; harita/liste ayrı kartlar; harita `/venues/map` açar; AI butonu snackbar gösterir; Günün İpucu 3-4 kompakt kart, tıklayınca detay, gün içinde aynı kartlar; hata durumunda "Tekrar dene"; Popüler Konular 4 kart, her biri ilgili konuyu açar; Rehber sekmesi eskisi gibi; Arama sekmesinde ürün arama çalışır.
