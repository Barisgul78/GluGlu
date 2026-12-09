import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbars.dart';
import '../../data/services/feedback_service.dart';

const _kMinMessageLength = 10;
const _kMaxMessageLength = 1000;
const _kTypes = ['Ürün önerisi', 'Hata bildirimi', 'Diğer'];

Future<void> showFeedbackSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSizes.radiusXl),
      ),
    ),
    builder: (_) => const _FeedbackSheet(),
  );
}

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final _brandController = TextEditingController();
  final _productController = TextEditingController();
  final _messageController = TextEditingController();
  final _contactController = TextEditingController();
  // Aynı ref ile yeniden deneme: çevrimdışı kuyruğa alınan yazma çift kayıt oluşturmaz.
  final _ref = FeedbackService.newRef();

  String _type = _kTypes.first;
  String? _messageError;
  bool _sending = false;

  @override
  void dispose() {
    _brandController.dispose();
    _productController.dispose();
    _messageController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  bool get _isProductSuggestion => _type == _kTypes.first;

  String _errorText(Object e) {
    if (e is TimeoutException ||
        (e is FirebaseException && e.code == 'unavailable')) {
      return 'İnternet bağlantını kontrol edip tekrar dene.';
    }
    if (e is FirebaseException && e.code == 'permission-denied') {
      return 'Geri bildirim şu an gönderilemiyor.';
    }
    if (e.toString().contains('cok-sik')) {
      return 'Lütfen biraz bekleyip tekrar dene.';
    }
    return 'Bir hata oluştu. Lütfen tekrar dene.';
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_messageController.text.trim().length < _kMinMessageLength) {
      setState(() => _messageError =
          'Lütfen en az $_kMinMessageLength karakterlik bir mesaj yaz.');
      return;
    }
    setState(() {
      _messageError = null;
      _sending = true;
    });
    // Sayfa kapandıktan sonra da snackbar gösterebilmek için önceden alınır.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await FeedbackService.submit(
        _ref,
        tur: _type,
        mesaj: _messageController.text.trim(),
        marka: _isProductSuggestion ? _brandController.text.trim() : null,
        urunAdi: _isProductSuggestion ? _productController.text.trim() : null,
        iletisim: _contactController.text.trim(),
      ).timeout(const Duration(seconds: 10));
      // Kullanıcı gönderirken sayfayı kapattıysa başka bir rotayı kapatmayalım.
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Geri bildirimin bize ulaştı. Teşekkürler!',
            style: GoogleFonts.manrope(
                color: kOnSurface, fontWeight: FontWeight.w600),
          ),
          backgroundColor: kSurfaceContainerHigh,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint('Geri bildirim gönderme hatası: $e');
      if (!mounted) return;
      showErrorSnackBar(context, _errorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  InputDecoration _decoration(String hint, {String? errorText}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          borderSide: BorderSide(color: color),
        );
    return InputDecoration(
      hintText: hint,
      errorText: errorText,
      counterText: '',
      filled: true,
      fillColor: kOnPrimary,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: AppSizes.space14,
      ),
      hintStyle: GoogleFonts.manrope(
        color: kOutline,
        fontSize: AppSizes.fontMd,
        fontWeight: FontWeight.w500,
      ),
      errorStyle: GoogleFonts.manrope(
        color: kError,
        fontSize: AppSizes.fontSm,
        fontWeight: FontWeight.w600,
      ),
      enabledBorder: border(kOutlineVariant),
      focusedBorder: border(kPrimary),
      errorBorder: border(kError),
      focusedErrorBorder: border(kError),
    );
  }

  TextStyle get _inputStyle => GoogleFonts.manrope(
        color: kOnSurface,
        fontSize: AppSizes.fontMd,
        fontWeight: FontWeight.w500,
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Klavye açılınca form yukarı kayar.
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          AppSizes.space14,
          AppSizes.screenPaddingH,
          AppSizes.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kOutlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.md),
            Text(
              'Ürün Öner / Geri Bildirim Gönder',
              style: GoogleFonts.manrope(
                color: kOnSurface,
                fontSize: AppSizes.fontXl,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSizes.space6),
            Text(
              'İncelenmesini istediğin ürünleri veya karşılaştığın sorunları bize ilet.',
              style: GoogleFonts.manrope(
                color: kOnSurfaceVariant,
                fontSize: AppSizes.font13,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
            const SizedBox(height: AppSizes.md),
            Wrap(
              spacing: AppSizes.sm,
              runSpacing: AppSizes.sm,
              children: [
                for (final type in _kTypes)
                  ChoiceChip(
                    label: Text(
                      type,
                      style: GoogleFonts.manrope(
                        color: _type == type ? kOnPrimary : kOnSurface,
                        fontSize: AppSizes.font13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    selected: _type == type,
                    showCheckmark: false,
                    selectedColor: kPrimary,
                    backgroundColor: kOnPrimary,
                    side: const BorderSide(color: kOutlineVariant),
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            if (_isProductSuggestion) ...[
              const SizedBox(height: AppSizes.space12),
              TextField(
                controller: _brandController,
                style: _inputStyle,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: _decoration('Marka (isteğe bağlı)'),
              ),
              const SizedBox(height: AppSizes.space10),
              TextField(
                controller: _productController,
                style: _inputStyle,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                decoration: _decoration('Ürün adı (isteğe bağlı)'),
              ),
            ],
            const SizedBox(height: AppSizes.space10),
            TextField(
              controller: _messageController,
              style: _inputStyle,
              minLines: 4,
              maxLines: 6,
              maxLength: _kMaxMessageLength,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration(
                'Mesajın',
                errorText: _messageError,
              ),
              onChanged: (_) {
                if (_messageError != null) setState(() => _messageError = null);
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSizes.xs),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _messageController,
                  builder: (_, value, __) => Text(
                    '${value.text.length}/$_kMaxMessageLength',
                    style: GoogleFonts.manrope(
                      color: kOnSurfaceVariant,
                      fontSize: AppSizes.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.space10),
            TextField(
              controller: _contactController,
              style: _inputStyle,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              maxLength: 120,
              decoration:
                  _decoration('Yanıt için e-posta / telefon (isteğe bağlı)'),
            ),
            const SizedBox(height: AppSizes.xs),
            Text(
              'Mesajın doğrudan ekibimize ulaşır. İletişim bilgisi vermezsen yanıt veremeyiz.',
              style: GoogleFonts.manrope(
                color: kOnSurfaceVariant,
                fontSize: AppSizes.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSizes.space12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _sending ? null : _send,
                style: FilledButton.styleFrom(
                  backgroundColor: kPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                  ),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Gönder',
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: AppSizes.font15,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
