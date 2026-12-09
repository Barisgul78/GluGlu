import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../auth/data/services/auth_service.dart';

// Uygulama içi geri bildirimler (geri_bildirimler/{id}). Rules yalnızca create'e izin verir.
class FeedbackService {
  FeedbackService._();

  static const _appVersion = 'v1.0.0';
  static const _cooldown = Duration(seconds: 60);
  static DateTime? _lastSentAt;

  // Çevrimdışıyken yazma kuyruğa alınır; tekrar denemede aynı ref kullanılırsa çift kayıt oluşmaz.
  static DocumentReference<Map<String, dynamic>> newRef() =>
      FirebaseFirestore.instance.collection(kGeriBildirimlerCollection).doc();

  static Future<void> submit(
    DocumentReference<Map<String, dynamic>> ref, {
    required String tur,
    required String mesaj,
    String? marka,
    String? urunAdi,
    String? iletisim,
  }) async {
    final uid = AuthService.currentUserId;
    if (uid == null) throw Exception('oturum-yok');

    final last = _lastSentAt;
    if (last != null && DateTime.now().difference(last) < _cooldown) {
      throw Exception('cok-sik');
    }

    await ref.set({
      'uid': uid,
      'tur': tur,
      'mesaj': mesaj,
      if (marka != null && marka.isNotEmpty) 'marka': marka,
      if (urunAdi != null && urunAdi.isNotEmpty) 'urun_adi': urunAdi,
      if (iletisim != null && iletisim.isNotEmpty) 'iletisim': iletisim,
      'uygulama_surumu': _appVersion,
      'olusturma_tarihi': FieldValue.serverTimestamp(),
    });
    _lastSentAt = DateTime.now();
  }
}
