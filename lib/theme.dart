import 'package:flutter/material.dart';

/// ألوان التطبيق (مأخوذة من أيقونة التطبيق: كحلي + برتقالي).
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF1B3556);
  static const Color navyDark = Color(0xFF0F2239);
  static const Color navyLight = Color(0xFF2C4D78);
  static const Color orange = Color(0xFFF29A1F);
  static const Color orangeDark = Color(0xFFD97F06);
  static const Color orangeSoft = Color(0xFFFFF1DE);
  static const Color bg = Color(0xFFEDF1F7);
  static const Color text = Color(0xFF15233A);
  static const Color muted = Color(0xFF64748B);
  static const Color line = Color(0xFFDCE3ED);
  static const Color danger = Color(0xFFD9402F);
}

ThemeData buildTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.navy,
    onPrimary: Colors.white,
    secondary: AppColors.orange,
    onSecondary: AppColors.navyDark,
    error: AppColors.danger,
    surface: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: AppColors.bg,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.orangeDark,
      selectionColor: Color(0x55F29A1F),
      selectionHandleColor: AppColors.orange,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.orange),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.navyDark,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
