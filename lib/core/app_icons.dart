import 'package:flutter/material.dart';

/// Icon keys are stored in the database as strings so every icon remains a
/// constant [IconData] (required by Flutter's icon tree shaking).
const Map<String, IconData> categoryIcons = {
  'salary': Icons.work_outline,
  'allowance': Icons.account_balance_wallet_outlined,
  'gift': Icons.card_giftcard_outlined,
  'investment': Icons.trending_up,
  'other-income': Icons.add_circle_outline,
  'food': Icons.restaurant_outlined,
  'transport': Icons.directions_car_outlined,
  'education': Icons.school_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'entertainment': Icons.sports_esports_outlined,
  'health': Icons.favorite_border,
  'bills': Icons.receipt_long_outlined,
  'other-expense': Icons.more_horiz,
};

IconData resolveCategoryIcon(String? key) {
  if (key == null) return Icons.category_outlined;
  return categoryIcons[key] ?? Icons.category_outlined;
}

const List<String> categoryIconOptions = [
  'food',
  'transport',
  'education',
  'shopping',
  'entertainment',
  'health',
  'bills',
  'salary',
  'allowance',
  'gift',
  'investment',
  'other-income',
  'other-expense',
];

/// A small, theme friendly set of identity colors for wallets and categories.
const List<Color> identityColors = [
  Color(0xFF478BFA),
  Color(0xFF35C995),
  Color(0xFFFF987F),
  Color(0xFFF5B85C),
  Color(0xFF9B8AFB),
  Color(0xFF4FC3F7),
  Color(0xFFE57373),
  Color(0xFF66BB6A),
];

Color resolveIdentityColor(int? value, Color fallback) {
  if (value == null) return fallback;
  return Color(value);
}
