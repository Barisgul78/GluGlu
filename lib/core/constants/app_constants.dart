// Firestore koleksiyon adları
const String kFavorilerCollection = 'favoriler';
const String kMekanlarCollection = 'mekanlar';
const String kUsersCollection = 'users';
const String kUsernamesCollection = 'usernames';
const String kRehberBilgileriCollection = 'rehber_bilgileri';
const String kSohbetlerCollection = 'sohbetler';
const String kGeriBildirimlerCollection = 'geri_bildirimler';

// Firebase AI Logic modeli; Gemini 2.5 serisi Developer API'de kapandı (404), kararlı güncel ad
const String kAiChatModel = 'gemini-3.8-flash';

// Firestore dokümanı 1MB sınırı ve model bağlamı şişmesin diye saklanan son mesaj sayısı
const int kAiChatMaxMessages = 50;
