import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/product.dart';
import '../../data/services/search_history_service.dart';
import '../../data/services/search_service.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../favorites/data/services/favorites_service.dart';
import '../../../profile/data/services/stats_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/snackbars.dart';
import '../../../../../core/widgets/safe_network_image.dart';
import '../widgets/product_status_badge.dart';
import '../../../../core/constants/app_sizes.dart';

class SearchScreen extends StatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String query = '';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<String> recentSearches = [];
  static const _allCategory = 'Tümü';
  String selectedCategory = _allCategory;
  Future<List<Product>>? _popularProductsFuture;

  List<Product> _searchResults = [];
  bool _searchLoading = false;
  Object? _searchError;
  Timer? _debounce;
  int _searchRequestId = 0;

  // Favori kalbi için canlı kimlik kümesi; detay/Favoriler'deki değişiklik de yansır.
  Set<String> _favoriteIds = {};
  StreamSubscription? _favoritesSub;

  // Çipler Firestore'daki ürünlerin `kategori` alanından gelir ('Tümü' hariç).
  List<String> _categories = [];
  bool _categoriesLoading = true;
  bool _categoriesError = false;

  bool get _hasActiveSearch =>
      query.isNotEmpty || selectedCategory != _allCategory;

  @override
  void initState() {
    super.initState();
    _popularProductsFuture = SearchService.fetchFeatured();
    _loadCategories();
    _loadRecentSearches();
    SearchHistoryService.clearedTick.addListener(_onHistoryCleared);
    _listenFavorites();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      query = widget.initialQuery!.trim().toLowerCase();
      _startNewSearch(query);
    }
  }

  void _listenFavorites() {
    final userId = AuthService.currentUserId;
    if (userId == null) return;
    _favoritesSub = FavoritesService.favoritesStream(userId).listen(
      (snap) {
        if (!mounted) return;
        final ids = (snap.data() as Map?)?['urun_idleri'] ?? [];
        setState(() => _favoriteIds = Set<String>.from(ids));
      },
      onError: (Object e) => debugPrint('Favori akışı hatası: $e'),
    );
  }

  Future<void> _loadCategories() async {
    setState(() {
      _categoriesLoading = true;
      _categoriesError = false;
    });
    try {
      final categories = await SearchService.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _categoriesLoading = false;
      });
    } catch (e) {
      debugPrint('Kategori yükleme hatası: $e');
      if (!mounted) return;
      setState(() {
        _categoriesError = true;
        _categoriesLoading = false;
      });
    }
  }

  void _onCategorySelected(String category) {
    if (category == selectedCategory) return;
    _debounce?.cancel();
    setState(() => selectedCategory = category);
    if (category == _allCategory && query.isEmpty) {
      // Filtre ve yazı yok: ana görünüme dön, bekleyen aramanın cevabını yok say.
      _searchRequestId++;
      setState(() {
        _searchResults = [];
        _searchError = null;
        _searchLoading = false;
      });
      return;
    }
    _startNewSearch(query);
  }

  Future<void> _startNewSearch(String q) async {
    final requestId = ++_searchRequestId;
    setState(() {
      _searchResults = [];
      _searchError = null;
      _searchLoading = true;
    });
    try {
      final results = await SearchService.searchByName(
        q,
        category: selectedCategory == _allCategory ? null : selectedCategory,
      );
      // Beklerken yeni bir arama başlamışsa bu cevap eski (stale) demektir, yok say.
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchResults = results;
        _searchLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchError = e;
        _searchLoading = false;
      });
    }
  }

  void _onQueryChanged(String value) {
    final q = value.trim();
    // Bekleyen/eski aramanın geç gelen cevabı yeni yazıyı bozmasın.
    _searchRequestId++;
    // Debounce beklerken de yükleniyor göster; yoksa 500 ms "bulunamadı" yazısı çıkar.
    setState(() {
      query = q.toLowerCase();
      _searchLoading = _hasActiveSearch;
    });
    _debounce?.cancel();
    if (q.isEmpty) {
      if (selectedCategory != _allCategory) {
        // Yazı silindi ama kategori seçili: kategorinin tüm ürünleri kalsın.
        _startNewSearch('');
        return;
      }
      setState(() {
        _searchResults = [];
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _startNewSearch(q);
    });
  }

  void _retrySearch() {
    _startNewSearch(query);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    _favoritesSub?.cancel();
    SearchHistoryService.clearedTick.removeListener(_onHistoryCleared);
    super.dispose();
  }

  Future<void> _toggleFavoriteFromSearch(Product product) async {
    final userId = AuthService.currentUserId;
    if (userId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Favorilere eklemek için giriş yapmanız gerekiyor.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    final wasFavorite = _favoriteIds.contains(product.id);
    try {
      await FavoritesService.toggleProductFavorite(product.id,
          isFavorite: wasFavorite);
    } catch (e) {
      debugPrint('Favori güncellenemedi: $e');
      if (mounted) {
        showErrorSnackBar(context, 'Favori güncellenemedi. Lütfen tekrar deneyin.');
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasFavorite
              ? '${product.name} favorilerden çıkarıldı.'
              : '${product.name} favorilere eklendi!'),
          duration: const Duration(seconds: 1),
          backgroundColor: kPrimary,
        ),
      );
    }
  }

  // Ayarlar'dan temizlendiğinde bellekteki liste de boşalsın (yoksa bir sonraki aramada geri yazılır).
  void _onHistoryCleared() {
    if (mounted) setState(() => recentSearches.clear());
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        recentSearches = prefs.getStringList(kRecentSearchesKey) ?? [];
      });
    }
  }

  Future<void> _saveSearch(String productName) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentSearches.remove(productName);
      recentSearches.insert(0, productName);
      if (recentSearches.length > 5) recentSearches.removeLast();
    });
    await prefs.setStringList(kRecentSearchesKey, recentSearches);
  }

  void _onSearchSubmitted(String value) {
    final userId = AuthService.currentUserId;
    if (userId != null && value.trim().isNotEmpty) {
      StatsService.incrementSearchCount(userId);
    }
  }

  Future<void> _clearSearches() async {
    await SearchHistoryService.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildSearchBar(),
            _buildCategoryChips(),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_hasActiveSearch) _buildLiveSearchList(),
                    if (!_hasActiveSearch) ...[
                      if (recentSearches.isNotEmpty) _buildRecentSearches(),
                      _buildPopularSection(),
                    ],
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

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.space20, AppSizes.space20, AppSizes.space20, AppSizes.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ürün Ara',
                  style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontSize: AppSizes.fontHeading,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: AppSizes.xs),
                Text(
                  'Güvenilir glutensiz ürünleri keşfedin',
                  style: GoogleFonts.manrope(
                    color: kOnSurfaceVariant,
                    fontSize: AppSizes.font13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.space20, AppSizes.xs, AppSizes.space20, AppSizes.space12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.md),
        decoration: BoxDecoration(
          color: kSurfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          border: Border.all(color: kOutlineVariant),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: kOnSurfaceVariant, size: AppSizes.icon20),
            const SizedBox(width: AppSizes.sm),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontSize: AppSizes.font15,
                    fontWeight: FontWeight.w600),
                onChanged: _onQueryChanged,
                onSubmitted: _onSearchSubmitted,
                decoration: InputDecoration(
                  hintText: 'Ürün, marka veya kategori...',
                  hintStyle: GoogleFonts.manrope(
                      color: kOnSurfaceVariant,
                      fontSize: AppSizes.font15,
                      fontWeight: FontWeight.w600),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.space14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
        children: [
          for (final cat in [_allCategory, ..._categories])
            Padding(
              padding: const EdgeInsets.only(right: AppSizes.sm),
              child: _categoryChip(cat),
            ),
          if (_categoriesLoading)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child:
                    CircularProgressIndicator(color: kPrimary, strokeWidth: 2),
              ),
            ),
          if (_categoriesError)
            GestureDetector(
              onTap: _loadCategories,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSizes.space14, vertical: AppSizes.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizes.radius20),
                  border: Border.all(color: kOutlineVariant),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.refresh, color: kPrimary, size: AppSizes.iconSm),
                    const SizedBox(width: AppSizes.space6),
                    Text(
                      'Kategoriler yüklenemedi, tekrar dene',
                      style: GoogleFonts.manrope(
                        color: kPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: AppSizes.font13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _categoryChip(String cat) {
    final isSelected = selectedCategory == cat;
    return GestureDetector(
      onTap: () => _onCategorySelected(cat),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.md, vertical: AppSizes.sm),
        decoration: BoxDecoration(
          color: isSelected ? kPrimary : kSurfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppSizes.radius20),
          border: Border.all(color: isSelected ? kPrimary : kOutlineVariant),
        ),
        child: Center(
          child: Text(
            cat,
            style: GoogleFonts.manrope(
              color: isSelected ? kOnPrimary : kOnSurface,
              fontWeight: FontWeight.w600,
              fontSize: AppSizes.font13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentSearches() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.space20, AppSizes.space20, AppSizes.space20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Son Aramalar',
                style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: AppSizes.fontLg),
              ),
              GestureDetector(
                onTap: _clearSearches,
                child: Text('Temizle',
                    style: GoogleFonts.manrope(
                        color: kPrimary,
                        fontSize: AppSizes.font13,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.space10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: recentSearches.map(_recentSearchTag).toList()),
          ),
        ],
      ),
    );
  }

  Widget _recentSearchTag(String text) {
    return GestureDetector(
      onTap: () {
        _debounce?.cancel();
        _searchController.text = text;
        query = text.toLowerCase();
        _startNewSearch(query);
      },
      child: Container(
        margin: const EdgeInsets.only(right: AppSizes.sm),
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.space12, vertical: AppSizes.sm),
        decoration: BoxDecoration(
          color: kSurfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          border: Border.all(color: kOutlineVariant),
        ),
        child: Row(
          children: [
            const Icon(Icons.history, color: kOnSurfaceVariant, size: 14),
            const SizedBox(width: AppSizes.space6),
            Text(text,
                style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontSize: AppSizes.font13,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildPopularSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.space20, AppSizes.space20, AppSizes.space20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Popüler Ürünler',
            style: GoogleFonts.manrope(
                color: kOnSurface, fontWeight: FontWeight.bold, fontSize: AppSizes.fontLg),
          ),
          const SizedBox(height: AppSizes.space12),
          FutureBuilder<List<Product>>(
            future: _popularProductsFuture,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                    child: CircularProgressIndicator(color: kPrimary),
                  ),
                );
              }
              final products = snap.data ?? [];
              if (products.isEmpty) {
                return Text(
                  'Henüz ürün eklenmemiş.',
                  style: GoogleFonts.manrope(
                      color: kOnSurfaceVariant,
                      fontSize: AppSizes.fontMd,
                      fontWeight: FontWeight.w600),
                );
              }
              return Column(
                children: products.map((product) {
                  return GestureDetector(
                    onTap: () => context.push('/urun', extra: product),
                    child: _popularCard(
                      name: product.name,
                      brand: product.brand,
                      category: product.category,
                      status: product.status,
                      imageUrl: product.imageUrl,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _popularCard({
    required String name,
    required String brand,
    required String category,
    required ProductStatus status,
    required String imageUrl,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.space12),
      padding: const EdgeInsets.all(AppSizes.space12),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        border: Border.all(color: kOutlineVariant),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                child: SafeNetworkImage(
                  imageUrl: imageUrl,
                  width: 80,
                  height: 80,
                  fallbackIcon: Icons.fastfood,
                ),
              ),
              Positioned(
                top: 4,
                left: 4,
                child: ProductStatusBadge(
                  status: status,
                  borderRadius: 5,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSizes.space14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  brand.toUpperCase(),
                  style: GoogleFonts.manrope(
                    color: kOnSurfaceVariant,
                    fontSize: AppSizes.fontXs,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: AppSizes.space2),
                Text(
                  name,
                  style: GoogleFonts.manrope(
                    color: kOnSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: AppSizes.font15,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSizes.space6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSizes.sm, vertical: 3),
                  decoration: BoxDecoration(
                    color: kSurfaceContainerHigh,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    category,
                    style: GoogleFonts.manrope(
                        color: kOnSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: kOutlineVariant, size: AppSizes.icon20),
        ],
      ),
    );
  }

  Widget _buildLiveSearchList() {
    if (_searchLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.xl),
          child: CircularProgressIndicator(color: kPrimary),
        ),
      );
    }

    if (_searchError != null) {
      debugPrint('Ürün yükleme hatası: $_searchError');
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH, vertical: AppSizes.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ürünler yüklenirken bir hata oluştu.',
              style: GoogleFonts.manrope(
                  color: kOnSurfaceVariant,
                  fontSize: AppSizes.fontMd,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSizes.sm),
            TextButton(
              onPressed: _retrySearch,
              style: TextButton.styleFrom(
                foregroundColor: kPrimary,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Tekrar Dene',
                style: GoogleFonts.manrope(
                    fontWeight: FontWeight.w600, fontSize: AppSizes.font13),
              ),
            ),
          ],
        ),
      );
    }

    final results = _searchResults;

    if (results.isEmpty) {
      final hasCategory = selectedCategory != _allCategory;
      final emptyText = query.isEmpty
          ? '"$selectedCategory" kategorisinde ürün bulunamadı.'
          : hasCategory
              ? '"$query" ile "$selectedCategory" kategorisinde eşleşen ürün bulunamadı.'
              : '"$query" ile eşleşen ürün bulunamadı.';
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH, vertical: AppSizes.space20),
        child: Text(
          emptyText,
          style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.fontMd,
              fontWeight: FontWeight.w600),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSizes.space20, AppSizes.md, AppSizes.space20, AppSizes.sm),
          child: Text(
            '${results.length} sonuç',
            style: GoogleFonts.manrope(
                color: kOnSurfaceVariant,
                fontSize: AppSizes.font13,
                fontWeight: FontWeight.w600),
          ),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
          itemCount: results.length,
          itemBuilder: (context, index) =>
              _buildSearchResultCard(context, results[index]),
        ),
      ],
    );
  }

  Widget _buildSearchResultCard(BuildContext context, Product product) {
    return GestureDetector(
      onTap: () {
        _saveSearch(product.name);
        context.push('/urun', extra: product);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSizes.space12),
        padding: const EdgeInsets.all(AppSizes.space12),
        decoration: BoxDecoration(
          color: kOnPrimary,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          boxShadow: [
            BoxShadow(
              color: kOnSurface.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  child: SafeNetworkImage(
                    imageUrl: product.imageUrl,
                    width: 72,
                    height: 72,
                    fallbackIcon: Icons.fastfood,
                  ),
                ),
                Positioned(
                  top: 4,
                  left: 4,
                  child: ProductStatusBadge(
                    status: product.status,
                    borderRadius: 5,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppSizes.space14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.brand.toUpperCase(),
                    style: GoogleFonts.manrope(
                      color: kOnSurfaceVariant,
                      fontSize: AppSizes.fontXs,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: AppSizes.space2),
                  Text(
                    product.name,
                    style: GoogleFonts.manrope(
                      color: kOnSurface,
                      fontWeight: FontWeight.bold,
                      fontSize: AppSizes.font15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSizes.xs),
                  Text(
                    product.category,
                    style: GoogleFonts.manrope(
                        color: kOnSurfaceVariant,
                        fontSize: AppSizes.fontSm,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => _toggleFavoriteFromSearch(product),
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.space6),
                child: Icon(
                  _favoriteIds.contains(product.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: kSecondary,
                  size: AppSizes.icon20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
