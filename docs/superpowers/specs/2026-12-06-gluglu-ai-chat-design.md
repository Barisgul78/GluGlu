# GluGu AI Sohbeti

## Amaç
Anasayfadaki "GluGu AI" kartı bugün hardcoded (çip/alan/buton "çok yakında" snackbar'ı gösteriyor). Kullanıcı karta, çiplerden birine veya mesaj alanına dokununca tam ekran bir sohbet açılır; Gemini ile Türkçe konuşur. Sohbet geçmişi kullanıcıya özel olarak Firestore'da durur, uygulama kapanıp açılınca devam eder.

## Teknik Seçimler
- **Firebase AI Logic** (`firebase_ai`) + **Gemini Developer API** (`FirebaseAI.googleAI()`), model `gemini-2.5-flash`. API anahtarı uygulamada yok.
- **Flutter AI Toolkit** (`flutter_ai_toolkit`): `LlmChatView` + `FirebaseProvider`. Ekler ve ses kapalı (yalnızca metin).
- **App Check** (`firebase_app_check`): release'de Play Integrity / App Attest, debug'da debug provider. Enforce Console'dan, yalnızca AI Logic API'sine.
- Sistem talimatı `lib/features/ai_chat/data/ai_system_prompt.dart` içindeki `kGluGluSystemPrompt` sabitinde; içeriği proje sahibi yazar.

## Veri Modeli
Yeni koleksiyon **`sohbetler/{uid}`** (tek doküman, `favoriler/{uid}` deseni):
- `mesajlar` — List<Map>: `rol` (`"kullanici"` | `"asistan"`), `metin` (String), `tarih` (Timestamp). Son 50 mesaj tutulur.
- `guncelleme_tarihi` — Timestamp.

Rules: `request.auth.uid == userId` ile okuma/yazma (`favoriler` ile aynı). Hesap silmede `sohbetler/{uid}` silinir (users'tan önce; mevcut sıra korunur).

## Servis Katmanı
`AiChatService` (statik, `AiChatService._()`):
- `loadHistory()` → `List<AiChatMessage>`; giriş yoksa boş liste.
- `saveHistory(List<AiChatMessage>)` → `merge: true`, son 50 ile sınırlı.
- `clearHistory()` → dokümanı siler.
- `createModel()` → sistem talimatlı `GenerativeModel`.

Desen kaynağı: `FavoritesService` (tek doküman, uid kontrolü), hata `rethrow`.

## Ekran(lar)
`AiChatScreen` (`/gluglu-ai`, `rootNavigatorKey`): `Scaffold(backgroundColor: kBackground)` + AppBar (başlık "GluGu AI", "Sohbeti temizle" eylemi). Yükleme → loading / hata → Türkçe mesaj + "Tekrar dene" / sonra `LlmChatView`. Toolkit stili `LlmChatViewStyle` ile Manrope + `app_colors.dart` sabitlerine uydurulur. Alt notta "AI yanıtları glutensizlik garantisi vermez." uyarısı.
Çip metni `extra` (String) olarak gelirse ilk mesaj olarak gönderilir.

Anasayfa: `_aiSoon` kaldırılır; kart, çipler ve mesaj alanı `context.push('/gluglu-ai')` yapar.

## Kapsam Dışı
- Ürün/mekan verisiyle zenginleştirme (RAG), görsel/dosya/ses girdisi.
- Çoklu sohbet / oturum listesi, kullanım kotası veya `StatsService` entegrasyonu.
- Cloud Functions, `firebase_options` / google-services / native ayar değişikliği (gerekirse ayrıca onay).
- Barkod, Riverpod'a taşıma, tema/palet, anasayfanın diğer bölümleri.

## Doğrulama
`flutter analyze` → 0 issue. Manuel smoke:
1. Anasayfa > GluGu AI kartında "Etiket okuma" çipine bas → tam ekran sohbet açılır (sekme çubuğu yok), çip metni ilk mesaj olarak gider, cevap akarak gelir.
2. Mesaj alanına dokun → boş sohbet açılır; mesaj yaz → Türkçe cevap gelir.
3. Geri çık, tekrar gir → mesajlar duruyor. Uygulamayı kapat-aç → hâlâ duruyor.
4. "Sohbeti temizle" → onay → liste boşalır; yeniden girince boş.
5. Uçak modu → mesaj gönder → Türkçe hata mesajı, uygulama çökmez.
6. Debug token Console'a kayıtlı değilken AI hata verir; kayıttan sonra çalışır.
7. Hesap sil → Console'da `sohbetler/{uid}` silinmiş.
