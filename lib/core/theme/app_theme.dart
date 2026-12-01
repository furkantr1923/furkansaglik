import 'package:flutter/material.dart';

/// FURKAN SAĞLIK MERKEZİ tasarım sistemi.
/// Ana renkler: lacivert, turkuaz ve beyaz.
class AppColors {
  AppColors._();

  static const navy = Color(0xFF0B1F3A);
  static const navy2 = Color(0xFF13315C);
  static const navy3 = Color(0xFF1E4C86);
  static const turquoise = Color(0xFF12B5B0);
  static const turquoiseLight = Color(0xFF5EE6D8);
  static const turquoiseDark = Color(0xFF0B8C88);
  static const white = Color(0xFFFFFFFF);

  static const bgLight = Color(0xFFF3F6FB);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const bgDark = Color(0xFF060F1C);
  static const surfaceDark = Color(0xFF0E1B30);
  static const surfaceDark2 = Color(0xFF15253F);

  static const danger = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A524);
  static const success = Color(0xFF2FB67C);
  static const info = Color(0xFF3B82F6);
  static const purple = Color(0xFF8B5CF6);
  static const pink = Color(0xFFEC4899);
  static const orange = Color(0xFFF97316);

  static const brandGradient = LinearGradient(
    colors: [navy, navy3, turquoise],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const turquoiseGradient = LinearGradient(
    colors: [turquoiseDark, turquoise, turquoiseLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Kategori renkleri — tüm uygulamada tutarlı.
class CategoryColors {
  CategoryColors._();
  static const personal = AppColors.turquoise;
  static const ai = AppColors.purple;
  static const treatment = AppColors.info;
  static const lifestyle = AppColors.success;
  static const imaging = AppColors.navy3;
  static const specialty = AppColors.orange;
  static const education = AppColors.pink;
  static const emergency = AppColors.danger;
}

class AppTheme {
  AppTheme._();

  static const _font = 'Inter';

  static ThemeData light({bool highContrast = false}) => _build(Brightness.light, highContrast);
  static ThemeData dark({bool highContrast = false}) => _build(Brightness.dark, highContrast);

  static ThemeData _build(Brightness b, bool hc) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme(
      brightness: b,
      primary: dark ? AppColors.turquoise : AppColors.navy2,
      onPrimary: dark ? AppColors.navy : Colors.white,
      primaryContainer: dark ? AppColors.navy3 : const Color(0xFFDCEBFA),
      onPrimaryContainer: dark ? Colors.white : AppColors.navy,
      secondary: AppColors.turquoise,
      onSecondary: Colors.white,
      secondaryContainer: dark ? const Color(0xFF0D3B42) : const Color(0xFFD5F5F2),
      onSecondaryContainer: dark ? AppColors.turquoiseLight : AppColors.turquoiseDark,
      tertiary: AppColors.purple,
      onTertiary: Colors.white,
      error: AppColors.danger,
      onError: Colors.white,
      surface: hc ? (dark ? Colors.black : Colors.white) : (dark ? AppColors.surfaceDark : AppColors.surfaceLight),
      onSurface: hc ? (dark ? Colors.white : Colors.black) : (dark ? const Color(0xFFE8EEF7) : AppColors.navy),
      surfaceContainerHighest: dark ? AppColors.surfaceDark2 : const Color(0xFFE9EEF5),
      surfaceContainerHigh: dark ? const Color(0xFF13233B) : const Color(0xFFEFF3F8),
      surfaceContainer: dark ? const Color(0xFF101F36) : const Color(0xFFF4F7FB),
      surfaceContainerLow: dark ? const Color(0xFF0C192C) : const Color(0xFFF7F9FC),
      surfaceContainerLowest: dark ? AppColors.bgDark : Colors.white,
      onSurfaceVariant: hc ? (dark ? Colors.white : Colors.black) : (dark ? const Color(0xFF9FB0C8) : const Color(0xFF55657E)),
      outline: hc ? (dark ? Colors.white : Colors.black) : (dark ? const Color(0xFF2A3D5C) : const Color(0xFFD3DCE8)),
      outlineVariant: dark ? const Color(0xFF1E2F4A) : const Color(0xFFE3E9F1),
      shadow: Colors.black,
      inverseSurface: dark ? Colors.white : AppColors.navy,
      onInverseSurface: dark ? AppColors.navy : Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: _font,
      brightness: b,
      scaffoldBackgroundColor: hc ? scheme.surface : (dark ? AppColors.bgDark : AppColors.bgLight),
      visualDensity: VisualDensity.standard,
    );

    final radius = BorderRadius.circular(hc ? 10 : 16);
    final borderSide = hc ? BorderSide(color: scheme.onSurface, width: 2) : BorderSide.none;

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displaySmall: base.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(fontFamily: _font, fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: radius, side: hc ? borderSide : BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.surfaceDark2 : const Color(0xFFF1F5FA),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: borderSide),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: hc ? borderSide : BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.turquoise, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(64, hc ? 56 : 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(64, hc ? 56 : 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          side: BorderSide(color: hc ? scheme.onSurface : scheme.outline, width: hc ? 2 : 1),
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? AppColors.surfaceDark : Colors.white,
        indicatorColor: AppColors.turquoise.withValues(alpha: 0.18),
        surfaceTintColor: Colors.transparent,
        height: hc ? 84 : 72,
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontFamily: _font, fontSize: hc ? 14 : 12, fontWeight: FontWeight.w600)),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: dark ? AppColors.surfaceDark : Colors.white,
        indicatorColor: AppColors.turquoise.withValues(alpha: 0.18),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
