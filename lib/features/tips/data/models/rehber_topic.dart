import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Rehber konusu. `id`, Firestore `rehber_bilgileri.konu_id` ile eşleşir.
class RehberTopic {
  final String id;
  final String name;
  final String subtitle;
  final Color iconBg;
  final IconData icon;

  const RehberTopic({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.iconBg,
    required this.icon,
  });
}

const kRehberTopics = <RehberTopic>[
  RehberTopic(
    id: 'colyak-nedir',
    name: 'Çölyak Nedir?',
    subtitle: 'Belirtiler, tanı, kimlerde görülür',
    iconBg: kPastelGreen,
    icon: Icons.info_outline_rounded,
  ),
  RehberTopic(
    id: 'yeni-tani',
    name: 'Yeni Tanı Aldım',
    subtitle: 'İlk hafta, doktor, ilk alışveriş',
    iconBg: kPastelBlue,
    icon: Icons.assignment_turned_in_outlined,
  ),
  RehberTopic(
    id: 'mutfak-capraz-bulasma',
    name: 'Mutfak ve Çapraz Bulaşma',
    subtitle: 'Ayrı ekipman, güvenli hazırlık',
    iconBg: kPastelRed,
    icon: Icons.kitchen_outlined,
  ),
  RehberTopic(
    id: 'etiket-okuma',
    name: 'Etiket Okuma',
    subtitle: 'Etiketin neresine bakmalı',
    iconBg: kPastelGray,
    icon: Icons.label_outlined,
  ),
  RehberTopic(
    id: 'alisveris',
    name: 'Alışveriş Rehberi',
    subtitle: 'Market, marka, hazır ürünler',
    iconBg: kPastelYellow,
    icon: Icons.shopping_cart_outlined,
  ),
  RehberTopic(
    id: 'disarida-yemek-seyahat',
    name: 'Dışarıda Yemek ve Seyahat',
    subtitle: 'Restoran, otel, yurt dışı',
    iconBg: kPastelBlue,
    icon: Icons.flight_takeoff_rounded,
  ),
  RehberTopic(
    id: 'glutensiz-tarifler',
    name: 'Glutensiz Tarifler',
    subtitle: 'Pratik, evde yapılabilen',
    iconBg: kPastelOrange,
    icon: Icons.restaurant_menu_rounded,
  ),
  RehberTopic(
    id: 'cocuklarda-colyak',
    name: 'Çocuklarda Çölyak',
    subtitle: 'Ebeveyn rehberi, okul, kreş',
    iconBg: kPastelPink,
    icon: Icons.child_care_rounded,
  ),
  RehberTopic(
    id: 'hamilelik-emzirme',
    name: 'Hamilelik ve Emzirme',
    subtitle: 'Beslenme ve dikkat edilecekler',
    iconBg: kPastelPink,
    icon: Icons.pregnant_woman_rounded,
  ),
  RehberTopic(
    id: 'beslenme-eksiklikler',
    name: 'Beslenme ve Eksiklikler',
    subtitle: 'Demir, B12, kalsiyum, D vitamini',
    iconBg: kPastelGreen,
    icon: Icons.medication_outlined,
  ),
  RehberTopic(
    id: 'haklar-destekler',
    name: 'Haklar ve Destekler',
    subtitle: 'Sağlık raporu, SGK, belediye',
    iconBg: kPastelGreen,
    icon: Icons.account_balance_rounded,
  ),
];

/// Verilen id sırasına göre konuları döndürür; bilinmeyen id atlanır.
List<RehberTopic> rehberTopicsByIds(List<String> ids) {
  return [
    for (final id in ids)
      for (final t in kRehberTopics)
        if (t.id == id) t,
  ];
}
