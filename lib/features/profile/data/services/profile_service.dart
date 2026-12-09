import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_constants.dart';

// Kullanıcı profil verisi (users/{userId}) okuma/yazma
class ProfileService {
  static final _users = FirebaseFirestore.instance.collection(kUsersCollection);

  static Stream<DocumentSnapshot<Map<String, dynamic>>> userStream(String userId) =>
      _users.doc(userId).snapshots();

  // Tek seferlik okuma — realtime dinleyici gerekmeyen yerlerde (örn. form doldurma) kullanılır.
  static Future<DocumentSnapshot<Map<String, dynamic>>> getUser(String userId) =>
      _users.doc(userId).get();

  static Future<void> setDiagnosisDate(String userId, DateTime date) =>
      _users.doc(userId).set(
        {'tani_tarihi': Timestamp.fromDate(date)},
        SetOptions(merge: true),
      );

  // Kullanıcının kendi verisinin (profil + favoriler) JSON dökümü.
  // Timestamp jsonEncode ile serileştirilemez, ISO-8601 metne çevrilir.
  static Future<String> exportUserDataJson(String userId) async {
    final results = await Future.wait([
      _users.doc(userId).get(),
      FirebaseFirestore.instance.collection(kFavorilerCollection).doc(userId).get(),
    ]);
    final data = {
      'disa_aktarma_tarihi': DateTime.now().toIso8601String(),
      'profil': results[0].data() ?? {},
      'favoriler': results[1].data() ?? {},
    };
    return const JsonEncoder.withIndent('  ').convert(
      jsonDecode(jsonEncode(data, toEncodable: _encodeValue)),
    );
  }

  static Object? _encodeValue(Object? value) {
    if (value is Timestamp) return value.toDate().toIso8601String();
    return value.toString();
  }

  // İletişim/konum alanları opsiyonel: null verilen alan dokümandan silinir.
  static Future<void> updateContact(
    String userId, {
    String? telefon,
    String? sehir,
  }) =>
      _users.doc(userId).set(
        {
          'telefon': telefon ?? FieldValue.delete(),
          'sehir': sehir ?? FieldValue.delete(),
        },
        SetOptions(merge: true),
      );
}
