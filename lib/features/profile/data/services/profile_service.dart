import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_constants.dart';

// Kullanıcı profil verisi (users/{userId}) okuma/yazma
class ProfileService {
  static final _users = FirebaseFirestore.instance.collection(kUsersCollection);

  static Stream<DocumentSnapshot<Map<String, dynamic>>> userStream(
          String userId) =>
      _users.doc(userId).snapshots();

  // Tek seferlik okuma — realtime dinleyici gerekmeyen yerlerde (örn. form doldurma) kullanılır.
  static Future<DocumentSnapshot<Map<String, dynamic>>> getUser(
          String userId) =>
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
      FirebaseFirestore.instance
          .collection(kFavorilerCollection)
          .doc(userId)
          .get(),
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

  // Opsiyonel alanlar null verilirse dokümandan silinir; telefon vb. diğer alanlara dokunmaz.
  // tani_tarihi yalnızca kullanıcı değiştirdiyse yazılır (Sağlık yolculuğu kartındaki değer ezilmesin).
  static Future<void> updateProfilePrefs(
    String userId, {
    required String avatarTema,
    String? sehir,
    String? beslenmeNedeni,
    String? beslenmeNedeniDiger,
    DateTime? taniTarihi,
    bool taniTarihiDegisti = false,
  }) =>
      _users.doc(userId).set(
        {
          'avatar_tema': avatarTema,
          'sehir': sehir ?? FieldValue.delete(),
          'beslenme_nedeni': beslenmeNedeni ?? FieldValue.delete(),
          'beslenme_nedeni_diger': beslenmeNedeniDiger ?? FieldValue.delete(),
          if (taniTarihiDegisti)
            'tani_tarihi': taniTarihi == null
                ? FieldValue.delete()
                : Timestamp.fromDate(taniTarihi),
        },
        SetOptions(merge: true),
      );
}
