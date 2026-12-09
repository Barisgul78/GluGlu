import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../core/constants/app_sizes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/date_utils.dart' as du;
import '../../../../../core/utils/snackbars.dart';
import '../../../../../core/utils/string_utils.dart';
import '../../../../../core/utils/validators.dart';
import '../../../../../core/widgets/custom_button.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../data/profile_options.dart';
import '../../data/services/profile_service.dart';
import '../widgets/city_picker_sheet.dart';
import '../widgets/diagnosis_date_picker.dart';
import '../widgets/profile_ui.dart';

enum _UsernameStatus {
  idle,
  unchanged,
  checking,
  available,
  taken,
  invalid,
  error
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _adCtrl = TextEditingController();
  final _soyadCtrl = TextEditingController();
  final _kullaniciAdiCtrl = TextEditingController();
  final _digerCtrl = TextEditingController();

  String _currentUsername = '';
  String? _sehir;
  String _avatarId = kAvatarThemes.first.id;
  String? _dietReason;
  DateTime? _diagnosisDate;
  // Seçici/Temizle kullanılmadıysa tani_tarihi'ne dokunulmaz.
  bool _diagnosisTouched = false;
  bool _loading = true;
  bool _saving = false;

  // Debounce'lu kullanıcı adı kontrolü: search_screen'deki desenle aynı (Timer + istek no).
  Timer? _usernameTimer;
  int _usernameCheckId = 0;
  _UsernameStatus _usernameStatus = _UsernameStatus.idle;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final uid = AuthService.currentUserId;
    if (uid != null) {
      final doc = await ProfileService.getUser(uid);
      final data = doc.data();
      final username = data?['kullaniciAdi'] as String? ?? '';
      final sehir = data?['sehir'] as String?;
      final tani = data?['tani_tarihi'];
      final avatar = data?['avatar_tema'] as String?;
      final diet = data?['beslenme_nedeni'] as String?;
      if (mounted) {
        setState(() {
          _adCtrl.text = data?['ad'] as String? ?? '';
          _soyadCtrl.text = data?['soyad'] as String? ?? '';
          _sehir = (sehir == null || sehir.isEmpty) ? null : sehir;
          _diagnosisDate = tani is Timestamp ? tani.toDate() : null;
          _avatarId = kAvatarThemes.any((t) => t.id == avatar)
              ? avatar!
              : kAvatarThemes.first.id;
          _dietReason = kDietReasons.contains(diet) ? diet : null;
          _digerCtrl.text = data?['beslenme_nedeni_diger'] as String? ?? '';
          _currentUsername = username;
          _kullaniciAdiCtrl.text = username;
          _usernameStatus = username.isNotEmpty
              ? _UsernameStatus.unchanged
              : _UsernameStatus.idle;
          _loading = false;
        });
      }
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _usernameTimer?.cancel();
    _adCtrl.dispose();
    _soyadCtrl.dispose();
    _kullaniciAdiCtrl.dispose();
    _digerCtrl.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String raw) {
    _usernameTimer?.cancel();
    final name = raw.trim().toLowerCase();
    final checkId = ++_usernameCheckId;

    if (name.isNotEmpty && name == _currentUsername) {
      setState(() => _usernameStatus = _UsernameStatus.unchanged);
      return;
    }
    if (Validators.username(name) != null) {
      setState(() => _usernameStatus = _UsernameStatus.invalid);
      return;
    }
    setState(() => _usernameStatus = _UsernameStatus.checking);
    _usernameTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        final taken = await AuthService.isUsernameTaken(name);
        // Daha yeni bir yazıma ait değilse sonucu kullan.
        if (!mounted || checkId != _usernameCheckId) return;
        setState(() => _usernameStatus =
            taken ? _UsernameStatus.taken : _UsernameStatus.available);
      } catch (e) {
        debugPrint('Kullanıcı adı kontrolü hatası: $e');
        if (!mounted || checkId != _usernameCheckId) return;
        setState(() => _usernameStatus = _UsernameStatus.error);
      }
    });
  }

  Future<void> _pickCity() async {
    final city = await showCityPickerSheet(context, selected: _sehir);
    if (!mounted || city == null) return;
    setState(() => _sehir = city);
  }

  Future<void> _pickDiagnosisDate() async {
    final date =
        await showDiagnosisDatePicker(context, initialDate: _diagnosisDate);
    if (!mounted || date == null) return;
    setState(() {
      _diagnosisDate = date;
      _diagnosisTouched = true;
    });
  }

  Future<void> _save() async {
    final ad = _adCtrl.text.trim();
    // usernames dokümanları küçük harfli (kayıt ekranıyla aynı kural)
    final kullaniciAdi = _kullaniciAdiCtrl.text.trim().toLowerCase();
    if (ad.isEmpty || kullaniciAdi.isEmpty) {
      showErrorSnackBar(context, 'Ad ve kullanıcı adı boş bırakılamaz.');
      return;
    }
    final usernameError = Validators.username(kullaniciAdi);
    if (usernameError != null) {
      showErrorSnackBar(context, usernameError);
      return;
    }
    if (_usernameStatus == _UsernameStatus.taken) {
      showErrorSnackBar(context, 'Bu kullanıcı adı zaten alınmış.');
      return;
    }
    final diger = _digerCtrl.text.trim();
    if (_dietReason == kDietReasonOther && diger.isEmpty) {
      showErrorSnackBar(context, 'Lütfen beslenme nedenini yaz.');
      return;
    }

    setState(() => _saving = true);
    try {
      await AuthService.updateProfileBasics(
        ad: ad,
        soyad: _soyadCtrl.text.trim(),
        currentUsername: _currentUsername,
        newUsername: kullaniciAdi,
      );
      // Sonraki yazma patlarsa tekrar denemede kendi adı "alınmış" sayılmasın.
      _currentUsername = kullaniciAdi;
      final uid = AuthService.currentUserId;
      if (uid != null) {
        await ProfileService.updateProfilePrefs(
          uid,
          avatarTema: _avatarId,
          sehir: _sehir,
          beslenmeNedeni: _dietReason,
          beslenmeNedeniDiger: _dietReason == kDietReasonOther ? diger : null,
          taniTarihi: _diagnosisDate,
          taniTarihiDegisti: _diagnosisTouched,
        );
      }
      if (!mounted) return;
      showInfoSnackBar(context, 'Değişiklikler kaydedildi.');
      context.pop();
    } catch (e) {
      debugPrint('Profil kaydı hatası: $e');
      if (!mounted) return;
      final message = e.toString().contains('kullanici-adi-alinmis')
          ? 'Bu kullanıcı adı zaten alınmış.'
          : 'Değişiklikler kaydedilemedi. Lütfen tekrar deneyin.';
      showErrorSnackBar(context, message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: kPrimary))
            : Column(
                children: [
                  const ProfileHeader(title: 'Profili Düzenle'),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSizes.screenPaddingH,
                        vertical: AppSizes.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildAvatarCard(),
                          const SizedBox(height: AppSizes.lg),
                          sectionHeading('Kişisel Bilgiler'),
                          _buildPersonalCard(),
                          const SizedBox(height: AppSizes.lg),
                          sectionHeading('Glutensiz Profilim'),
                          _buildGlutenCard(),
                          const SizedBox(height: AppSizes.lg),
                          AppButton(
                            label: 'Değişiklikleri Kaydet',
                            icon: Icons.check,
                            loading: _saving,
                            borderRadius: AppSizes.radiusLg,
                            onPressed: _save,
                          ),
                          const SizedBox(height: AppSizes.lg),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: cardDecoration(radius: AppSizes.radiusXl - 4),
      child: child,
    );
  }

  Widget _buildAvatarCard() {
    final name = AuthService.currentUser?.displayName;
    return _card(
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: avatarColorFor(_avatarId),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                initials(name),
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: AppSizes.fontXxl,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.space14),
          Text(
            'Avatar Teması Seç (İzin veya depolama gerektirmez)',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.fontSm,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSizes.space12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final theme in kAvatarThemes)
                GestureDetector(
                  onTap: () => setState(() => _avatarId = theme.id),
                  child: Container(
                    width: 38,
                    height: 38,
                    margin: const EdgeInsets.symmetric(horizontal: AppSizes.xs),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.id == _avatarId
                            ? kOnSurface
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: theme.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUsernameField() {
    final status = _usernameStatus;
    final ok = status == _UsernameStatus.unchanged ||
        status == _UsernameStatus.available;
    final bad =
        status == _UsernameStatus.taken || status == _UsernameStatus.invalid;

    String? label;
    if (ok) {
      label = '✓ Kullanılabilir';
    } else if (status == _UsernameStatus.taken) {
      label = '✗ Alınmış';
    } else if (status == _UsernameStatus.invalid) {
      label = 'Geçersiz biçim';
    } else if (status == _UsernameStatus.checking) {
      label = 'Kontrol ediliyor…';
    } else if (status == _UsernameStatus.error) {
      label = 'Kontrol edilemedi';
    }

    Widget? suffix;
    if (status == _UsernameStatus.checking) {
      suffix = const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: kPrimary),
      );
    } else if (ok || status == _UsernameStatus.taken) {
      suffix = Icon(
        Icons.circle,
        color: ok ? kBadgeSuccess : kError,
        size: AppSizes.sm,
      );
    }

    return _LabeledField(
      label: 'Kullanıcı Adı (a-z, 0-9, _)',
      controller: _kullaniciAdiCtrl,
      icon: Icons.alternate_email,
      onChanged: _onUsernameChanged,
      suffix: suffix,
      labelTrailing: label == null
          ? null
          : Text(
              label,
              style: GoogleFonts.manrope(
                color: ok ? kBadgeSuccess : (bad ? kError : kOnSurfaceVariant),
                fontSize: AppSizes.font13,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }

  Widget _buildPersonalCard() {
    return _card(
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _LabeledField(label: 'Ad', controller: _adCtrl),
              ),
              const SizedBox(width: AppSizes.sm + 4),
              Expanded(
                child: _LabeledField(label: 'Soyad', controller: _soyadCtrl),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.md),
          _buildUsernameField(),
        ],
      ),
    );
  }

  Widget _buildGlutenCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel(label: 'Glutensiz Beslenme Nedenim'),
          const SizedBox(height: AppSizes.sm),
          for (var i = 0; i < kDietReasons.length; i += 2) ...[
            if (i > 0) const SizedBox(height: AppSizes.sm + 2),
            Row(
              children: [
                Expanded(child: _buildDietChip(kDietReasons[i])),
                const SizedBox(width: AppSizes.sm + 2),
                Expanded(
                  child: i + 1 < kDietReasons.length
                      ? _buildDietChip(kDietReasons[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
          if (_dietReason == kDietReasonOther) ...[
            const SizedBox(height: AppSizes.sm + 2),
            _FieldBox(
              child: TextField(
                controller: _digerCtrl,
                maxLines: 1,
                maxLength: kDietReasonOtherMaxLength,
                textCapitalization: TextCapitalization.sentences,
                style: GoogleFonts.manrope(
                  color: kOnSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: AppSizes.fontMd + 1,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  hintText: 'Nedenini yaz',
                  hintStyle: GoogleFonts.manrope(
                    color: kOnSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: AppSizes.fontMd + 1,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSizes.md),
          _LabeledSelect(
            label: 'Tanı / Başlangıç Tarihi',
            icon: Icons.calendar_month_outlined,
            value: _diagnosisDate == null
                ? null
                : du.formatMonthYear(_diagnosisDate!),
            hint: 'Tarih seç',
            labelTrailing: _LinkText(
              'Temizle',
              onTap: () => setState(() {
                _diagnosisDate = null;
                _diagnosisTouched = true;
              }),
            ),
            onTap: _pickDiagnosisDate,
          ),
          const SizedBox(height: AppSizes.md),
          _LabeledSelect(
            label: 'Şehir (İsteğe bağlı · Mekan filtresi için)',
            icon: Icons.location_on_outlined,
            value: _sehir,
            hint: 'Şehir seç',
            labelTrailing: _LinkText(
              'Seçimi Kaldır',
              onTap: () => setState(() => _sehir = null),
            ),
            onTap: _pickCity,
          ),
        ],
      ),
    );
  }

  Widget _buildDietChip(String label) {
    final selected = _dietReason == label;
    return GestureDetector(
      onTap: () => setState(() => _dietReason = selected ? null : label),
      child: Container(
        height: 46,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.sm),
        decoration: BoxDecoration(
          color: selected ? kPrimaryFixed : kPastelGray,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          border: Border.all(
            color: selected ? kPrimary : Colors.transparent,
          ),
        ),
        child: Text(
          selected ? '✓ $label' : label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.manrope(
            color: selected ? kPrimary : kOnSurface,
            fontSize: AppSizes.font13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

// Kart içi alan: üstte etiket (+ opsiyonel sağ eleman), altında dolgulu input kutusu.
class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    this.icon,
    this.labelTrailing,
    this.suffix,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final Widget? labelTrailing;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label: label, trailing: labelTrailing),
        const SizedBox(height: AppSizes.sm),
        _FieldBox(
          icon: icon,
          suffix: suffix,
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            maxLines: 1,
            style: GoogleFonts.manrope(
              color: kOnSurface,
              fontWeight: FontWeight.w700,
              fontSize: AppSizes.fontMd + 1,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }
}

// Tıklanınca seçici açan (dropdown görünümlü) alan.
class _LabeledSelect extends StatelessWidget {
  const _LabeledSelect({
    required this.label,
    required this.icon,
    required this.hint,
    required this.onTap,
    this.value,
    this.labelTrailing,
  });

  final String label;
  final IconData icon;
  final String hint;
  final String? value;
  final Widget? labelTrailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label: label, trailing: labelTrailing),
        const SizedBox(height: AppSizes.sm),
        _FieldBox(
          icon: icon,
          onTap: onTap,
          suffix: const Icon(Icons.arrow_drop_down,
              color: kOnSurfaceVariant, size: AppSizes.iconMd),
          child: Text(
            value ?? hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: hasValue ? kOnSurface : kOnSurfaceVariant,
              fontWeight: FontWeight.w700,
              fontSize: AppSizes.fontMd + 1,
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.font13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSizes.sm),
          trailing!,
        ],
      ],
    );
  }
}

// Dolgulu, yuvarlak köşeli input kutusu: [ikon] [içerik] [sağ ek].
class _FieldBox extends StatelessWidget {
  const _FieldBox({required this.child, this.icon, this.suffix, this.onTap});

  final Widget child;
  final IconData? icon;
  final Widget? suffix;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.space14,
          vertical: AppSizes.sm + 4,
        ),
        decoration: BoxDecoration(
          color: kPastelGray,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: kOnSurfaceVariant, size: AppSizes.icon20),
              const SizedBox(width: AppSizes.sm + 4),
            ],
            Expanded(child: child),
            if (suffix != null) ...[
              const SizedBox(width: AppSizes.sm),
              suffix!
            ],
          ],
        ),
      ),
    );
  }
}

// Etiketin sağındaki altı çizili eylem bağlantısı ("Temizle", "Seçimi Kaldır").
class _LinkText extends StatelessWidget {
  const _LinkText(this.text, {required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.manrope(
          color: kSecondary,
          fontSize: AppSizes.font13,
          fontWeight: FontWeight.w800,
          decoration: TextDecoration.underline,
          decorationColor: kSecondary,
        ),
      ),
    );
  }
}
