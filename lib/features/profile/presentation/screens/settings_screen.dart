import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../core/constants/app_sizes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/snackbars.dart';
import '../../../auth/data/services/auth_service.dart';
import '../widgets/profile_ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isDeleting = false;

  Future<void> _confirmAndDeleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kOnPrimary,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusLg)),
        title: Text(
          'Hesabı silmek istediğine emin misin?',
          style: GoogleFonts.manrope(
            color: kOnSurface,
            fontWeight: FontWeight.bold,
            fontSize: AppSizes.font17,
          ),
        ),
        content: Text(
          'Bu işlem geri alınamaz. Tüm ürün/mekan/makale favorilerin ve profil bilgilerin kalıcı olarak silinir.',
          style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.fontMd,
              fontWeight: FontWeight.w500),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Vazgeç',
                style: GoogleFonts.manrope(
                    color: kOnSurfaceVariant, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Sil',
                style: GoogleFonts.manrope(
                    color: kError, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    setState(() => _isDeleting = true);
    try {
      await AuthService.deleteAccount();
      if (!context.mounted) return;
      context.go('/sign');
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      showErrorSnackBar(context, AuthService.errorMessage(e.code));
    } catch (_) {
      if (!context.mounted) return;
      showErrorSnackBar(context, 'Bir hata oluştu. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<void> _signOut() async {
    await AuthService.signOut();
    if (!mounted) return;
    context.go('/sign');
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;
    final isAnonymous = AuthService.isAnonymous;
    final email = user?.email ?? '';

    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: Column(
          children: [
            const ProfileHeader(title: 'Ayarlar'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.screenPaddingH,
                  vertical: AppSizes.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionLabel('HESAP GÜVENLİĞİ'),
                    _buildSecuritySection(
                      email: email,
                      isAnonymous: isAnonymous,
                      emailVerified: user?.emailVerified ?? false,
                    ),
                    const SizedBox(height: AppSizes.lg),
                    const _SectionLabel('VERİ VE GEÇMİŞ'),
                    _buildDataSection(),
                    const SizedBox(height: AppSizes.lg),
                    const _SectionLabel('DESTEK VE YASAL'),
                    _buildSupportSection(),
                    const SizedBox(height: AppSizes.lg),
                    _buildSessionActions(),
                    const SizedBox(height: AppSizes.xl),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Satırların işlevi sonraki aşamada bağlanacak; şimdilik onTap yok.
  Widget _buildSecuritySection({
    required String email,
    required bool isAnonymous,
    required bool emailVerified,
  }) {
    return _SettingsCard(
      children: [
        _SettingsRow(
          title: email.isNotEmpty ? email : 'Misafir hesabı',
          subtitle: 'Kayıtlı e-posta adresi',
          trailing: isAnonymous ? null : _VerifiedPill(verified: emailVerified),
        ),
        const _SettingsRow(
          title: 'Şifre Sıfırlama Bağlantısı Gönder',
          subtitle: 'E-postana güvenli yenileme linki gelir',
          trailing: _ActionText('Gönder →', color: kOnSurface),
        ),
      ],
    );
  }

  Widget _buildDataSection() {
    return const _SettingsCard(
      children: [
        _SettingsRow(
          title: 'GluGu AI Sohbet Geçmişini Temizle',
          subtitle: 'Kayıtlı asistan mesajlarını siler',
          trailing: _ActionText('Temizle', color: kSecondary),
        ),
        _SettingsRow(
          title: 'Son Ürün Aramalarını Temizle',
          subtitle: 'Cihazdaki arama geçmişini sıfırlar',
          trailing: _ActionText('Sıfırla', color: kSecondary),
        ),
        _SettingsRow(
          title: 'Verilerimi Dışa Aktar (JSON)',
          subtitle: 'Profil ve favori özetini paylaş / kaydet',
          trailing: _ActionText(
            'İndir',
            color: kOnSurface,
            icon: Icons.file_download_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildSupportSection() {
    return const _SettingsCard(
      children: [
        _SettingsRow(
          leadingIcon: Icons.mark_email_unread_outlined,
          title: 'Ürün Öner / Geri Bildirim Gönder',
          trailing: _Chevron(),
        ),
        _SettingsRow(
          leadingIcon: Icons.favorite,
          leadingColor: kPrimary,
          title: "GluGlu'yu Arkadaşına Öner",
          trailing: _Chevron(),
        ),
        _SettingsRow(
          leadingIcon: Icons.lock_outline,
          title: 'Gizlilik Politikası & Tıbbi Uyarı',
          trailing: _Chevron(),
        ),
        _SettingsRow(
          leadingIcon: Icons.description_outlined,
          title: 'Kullanım Koşulları',
          trailing: _VersionAndChevron(),
        ),
      ],
    );
  }

  Widget _buildSessionActions() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed: _signOut,
            style: OutlinedButton.styleFrom(
              backgroundColor: kOnPrimary,
              foregroundColor: kOnSurface,
              side: const BorderSide(color: kOutlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              ),
            ),
            child: Text(
              'Çıkış Yap',
              style: GoogleFonts.manrope(
                color: kOnSurface,
                fontWeight: FontWeight.w800,
                fontSize: AppSizes.font15,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSizes.space12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed:
                _isDeleting ? null : () => _confirmAndDeleteAccount(context),
            style: OutlinedButton.styleFrom(
              backgroundColor: kErrorContainer.withValues(alpha: 0.6),
              side: BorderSide(color: kError.withValues(alpha: 0.3)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              ),
            ),
            child: _isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: kError),
                  )
                : Text(
                    'Hesabı ve Tüm Verileri Kalıcı Sil',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      color: kOnErrorContainer,
                      fontWeight: FontWeight.w800,
                      fontSize: AppSizes.font15,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

// Kartın üstündeki büyük harfli küçük bölüm etiketi.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.sm + 4),
      child: Text(
        text,
        style: GoogleFonts.manrope(
          color: kOnSurfaceVariant,
          fontWeight: FontWeight.w800,
          fontSize: AppSizes.font13,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

// Beyaz kart; satırlar arasına ince ayraç koyar.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: cardDecoration(radius: AppSizes.radiusXl - 4),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) sectionDivider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

// Kart içi satır: isteğe bağlı sol ikon, başlık/alt yazı, sağ eleman.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    this.subtitle,
    this.trailing,
    this.leadingIcon,
    this.leadingColor = kOnSurface,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? leadingIcon;
  final Color leadingColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: AppSizes.space14,
      ),
      child: Row(
        children: [
          if (leadingIcon != null) ...[
            Icon(leadingIcon, color: leadingColor, size: AppSizes.icon20),
            const SizedBox(width: AppSizes.space12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: AppSizes.fontMd,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSizes.space2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      color: kOnSurfaceVariant,
                      fontSize: AppSizes.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSizes.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

// Sağdaki metin eylemi ("Temizle", "Gönder →" ...).
class _ActionText extends StatelessWidget {
  const _ActionText(this.text, {required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          style: GoogleFonts.manrope(
            color: color,
            fontSize: AppSizes.font13,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (icon != null) ...[
          const SizedBox(width: AppSizes.xs),
          Icon(icon, color: color, size: AppSizes.iconSm),
        ],
      ],
    );
  }
}

class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill({required this.verified});

  final bool verified;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.space12,
        vertical: AppSizes.space6,
      ),
      decoration: BoxDecoration(
        color: verified ? kPrimaryFixed : kErrorContainer,
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
      ),
      child: Text(
        verified ? 'Doğrulandı' : 'Doğrulanmadı',
        style: GoogleFonts.manrope(
          color: verified ? kPrimary : kOnErrorContainer,
          fontSize: AppSizes.fontSm,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _VersionAndChevron extends StatelessWidget {
  const _VersionAndChevron();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'v1.0.0',
          style: GoogleFonts.manrope(
            color: kOnSurfaceVariant,
            fontSize: AppSizes.fontSm,
            fontWeight: FontWeight.w700,
          ),
        ),
        const _Chevron(),
      ],
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => const Icon(Icons.chevron_right,
      color: kOnSurfaceVariant, size: AppSizes.icon22);
}
