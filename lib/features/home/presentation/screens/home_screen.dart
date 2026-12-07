import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/constants/app_sizes.dart';
import '../../../../../core/utils/date_utils.dart' as du;
import '../../../tips/presentation/widgets/tip_image.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../tips/data/models/rehber_topic.dart';
import '../../../tips/data/models/tip.dart';
import '../../../tips/data/services/rehber_service.dart';

// Popüler Konular'da gösterilen Rehber konuları (içeriği dolu olanlar)
const _popularTopicIds = [
  'colyak-nedir',
  'yeni-tani',
  'mutfak-capraz-bulasma',
  'etiket-okuma',
];

// Günün İpucu'nda gösterilecek en fazla soru sayısı
const _dailyTipCount = 4;

// ─────────────────────────────────────────────────────────────────────────────
// Ana Ekran
// ─────────────────────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _tipPageCtrl = PageController();
  int _currentTipPage = 0;
  List<Tip> _allTips = [];
  List<Tip> _dailyTips = [];
  bool _loadingTips = true;
  bool _tipsError = false;

  final _topics = rehberTopicsByIds(_popularTopicIds);

  @override
  void initState() {
    super.initState();
    _loadDailyTips();
  }

  @override
  void dispose() {
    _tipPageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDailyTips() async {
    setState(() {
      _loadingTips = true;
      _tipsError = false;
      _currentTipPage = 0;
    });
    try {
      final all = (await RehberService.fetchAll())
          .where((t) => t.title.isNotEmpty)
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      final picked = List<Tip>.of(all);
      // Tarihten tohumlanır: gün içinde aynı kartlar, gün değişince değişir
      final now = DateTime.now();
      picked.shuffle(Random(now.year * 10000 + now.month * 100 + now.day));
      if (!mounted) return;
      setState(() {
        _allTips = all;
        _dailyTips = picked.take(_dailyTipCount).toList();
        _loadingTips = false;
      });
    } catch (e) {
      debugPrint('Günün ipuçları yüklenemedi: $e');
      if (!mounted) return;
      setState(() {
        _tipsError = true;
        _loadingTips = false;
      });
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'İyi sabahlar';
    if (hour < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  String _firstName() {
    if (AuthService.isAnonymous) return 'Misafir';
    final name = AuthService.currentUser?.displayName ?? '';
    return name.isEmpty ? 'Kullanıcı' : name.split(' ').first;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.screenPaddingH),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSizes.lg),
                  _buildGreeting(),
                  const SizedBox(height: AppSizes.lg),
                  _buildSectionHeader(
                    'Günün İpucu',
                    onTap: () => context.push('/rehber'),
                  ),
                  const SizedBox(height: AppSizes.sm + 4),
                  _buildDailyTips(),
                  const SizedBox(height: AppSizes.xl),
                  _buildGluGuAiCard(),
                  const SizedBox(height: AppSizes.xl),
                  _buildSectionHeader(
                    'Popüler Konular',
                    onTap: () => context.push('/rehber'),
                  ),
                  const SizedBox(height: AppSizes.sm + 4),
                  _buildPopulerKonular(),
                  const SizedBox(height: AppSizes.xxl + AppSizes.lg),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────────
  Widget _buildAppBar() {
    return SliverAppBar(
      floating: true,
      snap: true,
      backgroundColor: kBackground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: AppSizes.screenPaddingH,
      title: Row(
        children: [
          const Spacer(),
          Text(
            'GluGlu',
            style: GoogleFonts.manrope(
              color: kPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  // ── Selamlama ─────────────────────────────────────────────────────────────
  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_greeting()}, ${_firstName()}!',
          style: GoogleFonts.manrope(
            color: kOnSurface,
            fontSize: 26,
            fontWeight: FontWeight.bold,
            height: 1.2,
          ),
        ),
        const SizedBox(height: AppSizes.xs),
        Text(
          'Bugün glutensiz ne yiyeceğiz?',
          style: GoogleFonts.manrope(
            color: kOnSurfaceVariant,
            fontSize: AppSizes.fontLg - 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ── Bölüm Başlığı ─────────────────────────────────────────────────────────
  Widget _buildSectionHeader(String title, {VoidCallback? onTap}) {
    return Row(
      children: [
        Text(
          title,
          style: GoogleFonts.manrope(
            color: kOnSurface,
            fontSize: AppSizes.fontXl - 1,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (onTap != null) ...[
          const Spacer(),
          GestureDetector(
            onTap: onTap,
            child: Text(
              'Tümü →',
              style: GoogleFonts.manrope(
                color: kPrimary,
                fontSize: AppSizes.fontMd,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── GluGu AI kartı: dokunulan her yer tam ekran sohbeti açar ─
  void _openAi([String? prompt]) => context.push('/gluglu-ai', extra: prompt);

  Widget _buildGluGuAiCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        color: kMapBackground,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                ),
                child: const Icon(Icons.auto_awesome_outlined,
                    color: kPrimary, size: AppSizes.icon22),
              ),
              const SizedBox(width: AppSizes.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GluGu AI',
                      style: GoogleFonts.manrope(
                        color: kOnSurface,
                        fontSize: AppSizes.fontLg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Glutensiz yaşam asistanın',
                      style: GoogleFonts.manrope(
                        color: kOnSurfaceVariant,
                        fontSize: AppSizes.fontSm,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.space12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.md, vertical: AppSizes.space12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            ),
            child: Text(
              'Merhaba ${_firstName()}!\nBugün sana nasıl yardımcı olayım?',
              style: GoogleFonts.manrope(
                color: kOnSurface,
                fontSize: AppSizes.fontMd,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: AppSizes.space12),
          Row(
            children: [
              Expanded(
                  child: _aiChip(
                      'Etiket okuma', 'Etiket okuma nasıl yapılır?')),
              const SizedBox(width: AppSizes.space10),
              Expanded(
                  child: _aiChip('Dışarıda yemek',
                      'Dışarıda yemek yerken nelere dikkat etmeliyim?')),
            ],
          ),
          const SizedBox(height: AppSizes.space12),
          // Gerçek TextField değil: dokununca sohbet ekranı açılır, yazma orada
          InkWell(
            onTap: _openAi,
            borderRadius: BorderRadius.circular(AppSizes.radiusFull),
            child: Container(
              height: 52,
              padding: const EdgeInsets.only(
                  left: AppSizes.md, right: AppSizes.space6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSizes.radiusFull),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mesajını yaz...',
                      style: GoogleFonts.manrope(
                        color: kOnSurfaceVariant,
                        fontSize: AppSizes.fontMd,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: kPrimary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_upward_rounded,
                        color: kOnPrimary, size: AppSizes.icon20),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSizes.space10),
          Text(
            'AI yanıtları glutensizlik garantisi vermez.',
            style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.fontXs + 1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiChip(String label, String prompt) {
    return Material(
      color: kPrimaryFixed.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(AppSizes.radiusFull),
      child: InkWell(
        onTap: () => _openAi(prompt),
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSizes.space10),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                color: kOnSurface,
                fontSize: AppSizes.font13,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  // ── Günün İpucu (Rehber soruları, tam genişlik kart + noktalar) ───────────
  Widget _buildDailyTips() {
    if (_loadingTips) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
        child: Center(child: CircularProgressIndicator(color: kPrimary)),
      );
    }
    if (_tipsError) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'İpuçları yüklenemedi.',
              style: GoogleFonts.manrope(
                color: kOnSurfaceVariant,
                fontSize: AppSizes.fontMd,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: _loadDailyTips,
            child: Text(
              'Tekrar dene',
              style: GoogleFonts.manrope(
                color: kPrimary,
                fontSize: AppSizes.fontMd,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }
    if (_dailyTips.isEmpty) {
      return Text(
        'Henüz ipucu eklenmedi.',
        style: GoogleFonts.manrope(
          color: kOnSurfaceVariant,
          fontSize: AppSizes.fontMd,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    return Column(
      children: [
        // Gölgenin kırpılmaması için sayfa dikey boşluk taşır
        SizedBox(
          height: 118,
          child: PageView.builder(
            controller: _tipPageCtrl,
            itemCount: _dailyTips.length,
            onPageChanged: (i) => setState(() => _currentTipPage = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(
                  right: AppSizes.sm, top: AppSizes.xs, bottom: AppSizes.xs),
              child: _tipCard(_dailyTips[i]),
            ),
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _dailyTips.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: AppSizes.xs - 1),
              width: _currentTipPage == i ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentTipPage == i ? kPrimary : kOutlineVariant,
                borderRadius: BorderRadius.circular(AppSizes.radiusFull),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Dart toUpperCase Türkçe i/ı'yı bilmez; önce elle çevrilir
  String _trUpper(String s) =>
      s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  Widget _tipCard(Tip tip) {
    final radius = BorderRadius.circular(AppSizes.radiusLg);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: kOnSurface.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      // Ripple'ın görünmesi için Material, gölge Container'ın dışında kalır.
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push('/tips/detay', extra: tip),
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.space10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: TipImage(asset: tip.imageAsset),
                  ),
                ),
                const SizedBox(width: AppSizes.space12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _trUpper(tip.category),
                        style: GoogleFonts.manrope(
                          color: kOnSurfaceVariant,
                          fontSize: AppSizes.fontXs,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSizes.space2),
                      Text(
                        tip.title,
                        style: GoogleFonts.manrope(
                          color: kOnSurface,
                          fontSize: AppSizes.fontLg,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSizes.space2),
                      Text(
                        du.formatDate(tip.date),
                        style: GoogleFonts.manrope(
                          color: kOnSurfaceVariant,
                          fontSize: AppSizes.fontXs + 1,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: kOutline, size: AppSizes.icon20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Popüler Konular 2x2 ───────────────────────────────────────────────────
  Widget _buildPopulerKonular() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: _topics.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSizes.space12,
        mainAxisSpacing: AppSizes.space12,
        // Sabit yükseklik: dar ekranda da taşma olmaz
        mainAxisExtent: 80,
      ),
      itemBuilder: (_, i) => _topicCard(_topics[i]),
    );
  }

  Widget _topicCard(RehberTopic topic) {
    // Sayı, Günün İpucu için çekilen Rehber kartlarından türetilir
    final count = _loadingTips || _tipsError
        ? 0
        : _allTips.where((t) => t.topicId == topic.id).length;
    final radius = BorderRadius.circular(AppSizes.radiusLg);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: kOnSurface.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push('/tips',
              extra: {'topicId': topic.id, 'title': topic.name}),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.space10, vertical: AppSizes.space10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: topic.iconBg,
                    borderRadius: BorderRadius.circular(AppSizes.radiusSm + 2),
                  ),
                  child: Icon(topic.icon,
                      color: kOnSurfaceVariant, size: AppSizes.icon20),
                ),
                const SizedBox(width: AppSizes.sm),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        topic.name,
                        style: GoogleFonts.manrope(
                          color: kOnSurface,
                          fontSize: AppSizes.font13,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (count > 0) ...[
                        const SizedBox(height: AppSizes.space2),
                        Text(
                          '$count soru',
                          style: GoogleFonts.manrope(
                            color: kOnSurfaceVariant,
                            fontSize: AppSizes.fontXs + 1,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
