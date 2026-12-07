import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/data/services/auth_service.dart';
import '../ai_system_prompt.dart';
import '../models/ai_chat_message.dart';

class AiChatService {
  AiChatService._();

  static const _messagesField = 'mesajlar';
  static const _updatedField = 'guncelleme_tarihi';

  static DocumentReference<Map<String, dynamic>>? _doc() {
    final userId = AuthService.currentUserId;
    if (userId == null) return null;
    return FirebaseFirestore.instance
        .collection(kSohbetlerCollection)
        .doc(userId);
  }

  static Future<List<AiChatMessage>> loadHistory() async {
    final doc = _doc();
    if (doc == null) return [];
    final snap = await doc.get();
    final raw = snap.data()?[_messagesField] as List? ?? [];
    return [
      for (final item in raw)
        if (item is Map<String, dynamic>) AiChatMessage.fromMap(item),
    ];
  }

  // Yalnızca son kAiChatMaxMessages mesaj yazılır; liste tamamen değiştirilir
  // (merge: true diğer alanları korur, mesajlar dizisi üzerine yazılır).
  static Future<void> saveHistory(List<AiChatMessage> messages) async {
    final doc = _doc();
    if (doc == null) return;
    var start = messages.length > kAiChatMaxMessages
        ? messages.length - kAiChatMaxMessages
        : 0;
    // Gemini geçmişi kullanıcı mesajıyla başlamalı; kesme asistanın ortasına denk gelirse onu atla
    if (start < messages.length && messages[start].role == AiChatRole.asistan) {
      start++;
    }
    await doc.set({
      _messagesField: [for (final m in messages.skip(start)) m.toMap()],
      _updatedField: Timestamp.now(),
    }, SetOptions(merge: true));
  }

  static Future<void> clearHistory() async {
    final doc = _doc();
    if (doc == null) return;
    await doc.delete();
  }

  // Limited-use token: App Check token'ı tek istekte geçerli (replay koruması).
  static GenerativeModel createModel() {
    return FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true)
        .generativeModel(
      model: kAiChatModel,
      systemInstruction: Content.system(kGluGluSystemPrompt),
    );
  }
}
