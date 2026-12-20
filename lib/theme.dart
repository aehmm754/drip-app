import 'package:flutter/material.dart';

/// ألوان التطبيق (مأخوذة من أيقونة التطبيق: كحلي + برتقالي).
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF1B3556);
  static const Color navyDark = Color(0xFF12263F);
  static const Color orange = Color(0xFFF29A1F);
  static const Color bg = Color(0xFFF4F6FA);
  static const Color text = Color(0xFF1F2937);
  static const Color muted = Color(0xFF6B7280);
  static const Color line = Color(0xFFE5E7EB);
  static const Color danger = Color(0xFFD2483F);
}

ThemeData buildTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.navy,
    onPrimary: Colors.white,
    secondary: AppColors.orange,
    error: AppColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: AppColors.bg,
  );
}
