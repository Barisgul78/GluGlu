import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

// Avatar teması: Firestore'da `avatar_tema` alanına `id` yazılır.
class AvatarTheme {
  const AvatarTheme(this.id, this.color);

  final String id;
  final Color color;
}

const kAvatarThemes = [
  AvatarTheme('adacayi', kPrimary),
  AvatarTheme('toprak', kSecondary),
  AvatarTheme('orman', kPrimaryContainer),
  AvatarTheme('kakao', kOutline),
];

// Alan yoksa veya bilinmeyen bir değerse varsayılan (adaçayı) tema.
Color avatarColorFor(String? id) => kAvatarThemes
    .firstWhere((t) => t.id == id, orElse: () => kAvatarThemes.first)
    .color;

// Glutensiz beslenme nedeni (`beslenme_nedeni`); 'Diğer' için serbest metin
// `beslenme_nedeni_diger` alanında tutulur.
const kDietReasonOther = 'Diğer';
const kDietReasonOtherMaxLength = 40;
const kDietReasons = [
  'Çölyak Tanılı',
  'Gluten Hassasiyeti',
  'Çölyaklı Yakını',
  'Glutensiz Yaşam',
  kDietReasonOther,
];
