import 'package:flutter/material.dart';

/// ألوان التطبيق: خلفية فاتحة مريحة، كحلي وبرتقالي من الأيقونة،
/// ولون واضح لكل نوع عملية (طالع أحمر، داخل أخضر...).
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF1B3556);
  static const Color navyDark = Color(0xFF0F2239);
  static const Color orange = Color(0xFFF29A1F);
  static const Color orangeDark = Color(0xFFD97F06);
  static const Color orangeSoft = Color(0xFFFFF3E2);

  static const Color bg = Color(0xFFF4F6FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color text = Color(0xFF142033);
  static const Color muted = Color(0xFF6B778C);
  static const Color line = Color(0xFFE3E8EF);
  static const Color danger = Color(0xFFE5484D);

  /// تسليم (مصاري طالعة)
  static const Color out = Color(0xFFE5484D);

  /// قبض (مصاري داخلة)
  static const Color inn = Color(0xFF12A150);

  /// استلام بضاعة
  static const Color goods = Color(0xFFC27C0E);

  /// بيع
  static const Color sale = Color(0xFF2F6FED);

  /// إنتاج
  static const Color production = Color(0xFF7C5CFC);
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
    surface: AppColors.surface,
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
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.orange.withAlpha(46),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        final bool selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppColors.navy : AppColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        final bool selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 26,
          color: selected ? AppColors.orangeDark : AppColors.muted,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.navyDark,
      behavior: SnackBarBehavior.floating,
      actionTextColor: AppColors.orange,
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
