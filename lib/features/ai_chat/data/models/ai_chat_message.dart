import 'package:cloud_firestore/cloud_firestore.dart';

enum AiChatRole {
  kullanici,
  asistan;

  static AiChatRole fromName(String? name) =>
      name == 'kullanici' ? AiChatRole.kullanici : AiChatRole.asistan;
}

class AiChatMessage {
  final AiChatRole role;
  final String text;
  final DateTime date;

  const AiChatMessage({
    required this.role,
    required this.text,
    required this.date,
  });

  factory AiChatMessage.fromMap(Map<String, dynamic> data) => AiChatMessage(
        role: AiChatRole.fromName(data['rol'] as String?),
        text: data['metin'] as String? ?? '',
        date: (data['tarih'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'rol': role.name,
        'metin': text,
        'tarih': Timestamp.fromDate(date),
      };
}
