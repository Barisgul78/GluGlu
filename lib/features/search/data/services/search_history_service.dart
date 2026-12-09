import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kRecentSearchesKey = 'recentSearches';

// Cihazdaki son ürün aramaları (SharedPreferences). SearchScreen sekme
// kabuğunda canlı kaldığı için temizlemeyi dinleyiciye de haber verir.
class SearchHistoryService {
  SearchHistoryService._();

  // Her temizlemede artar; SearchScreen bunu dinleyip bellekteki listeyi boşaltır.
  static final ValueNotifier<int> clearedTick = ValueNotifier<int>(0);

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kRecentSearchesKey);
    clearedTick.value++;
  }
}
