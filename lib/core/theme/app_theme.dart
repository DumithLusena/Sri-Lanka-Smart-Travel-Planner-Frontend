import 'package:flutter/material.dart';

import 'app_colors.dart';

class Spacing {
  Spacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double screen = 20;
}

class Radii {
  Radii._();
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class AppTheme {
  AppTheme._();

  static const String headingFont = 'Poppins';
  static const String bodyFont = 'Inter';

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.deepTeal,
      brightness: brightness,
      primary: isDark ? AppColors.tealLight : AppColors.deepTeal,
      onPrimary: isDark ? AppColors.darkBackground : AppColors.white,
      secondary: AppColors.warmAmber,
      onSecondary: AppColors.ink,
      tertiary: isDark ? const Color(0xFF9CC7FF) : const Color(0xFF3D7FC4),
      error: AppColors.danger,
      surface: isDark ? AppColors.darkSurface : AppColors.white,
      onSurface: isDark ? const Color(0xFFE6EEEC) : AppColors.ink,
    ).copyWith(
      surfaceContainerLowest: isDark ? AppColors.darkBackground : AppColors.white,
      surfaceContainerLow: isDark ? AppColors.darkSurface : const Color(0xFFF9FAF8),
      surfaceContainer: isDark ? AppColors.darkSurface : const Color(0xFFEEF2EE),
      surfaceContainerHigh: isDark ? AppColors.darkSurfaceHigh : const Color(0xFFE7ECE8),
      surfaceContainerHighest: isDark ? const Color(0xFF2C403C) : const Color(0xFFDFE6E2),
      onSurfaceVariant: isDark ? const Color(0xFFA9BAB6) : AppColors.inkMuted,
      outlineVariant: isDark ? const Color(0xFF34504B) : const Color(0xFFD5DDD9),
    );

    final base = ThemeData(useMaterial3: true, brightness: brightness, colorScheme: scheme);
    final text = _textTheme(base.textTheme, scheme);

    return base.copyWith(
      scaffoldBackgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkSurfaceHigh : AppColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.lg, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.sm + 4),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.sm + 4),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.sm + 4),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.sm + 4),
          borderSide: BorderSide(color: scheme.error),
        ),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 4)),
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 4)),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelMedium,
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.white,
        selectedColor: scheme.primary,
        showCheckmark: false,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        backgroundColor: isDark ? AppColors.darkSurfaceHigh : AppColors.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.white),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
        titleTextStyle: text.titleLarge,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.6), space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        subtitleTextStyle: text.bodySmall,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, ColorScheme scheme) {
    TextStyle? heading(TextStyle? s, double size, FontWeight w) => s?.copyWith(
      fontFamily: headingFont,
      fontSize: size,
      fontWeight: w,
      height: 1.25,
      letterSpacing: -0.2,
      color: scheme.onSurface,
    );
    TextStyle? body(TextStyle? s, double size, FontWeight w, {Color? color}) => s?.copyWith(
      fontFamily: bodyFont,
      fontSize: size,
      fontWeight: w,
      height: 1.45,
      color: color ?? scheme.onSurface,
    );
    return base.copyWith(
      displaySmall: heading(base.displaySmall, 34, FontWeight.w700),
      headlineLarge: heading(base.headlineLarge, 30, FontWeight.w700),
      headlineMedium: heading(base.headlineMedium, 26, FontWeight.w700),
      headlineSmall: heading(base.headlineSmall, 22, FontWeight.w600),
      titleLarge: heading(base.titleLarge, 19, FontWeight.w600),
      titleMedium: heading(base.titleMedium, 16, FontWeight.w600),
      titleSmall: heading(base.titleSmall, 14, FontWeight.w600),
      bodyLarge: body(base.bodyLarge, 16, FontWeight.w400),
      bodyMedium: body(base.bodyMedium, 14, FontWeight.w400),
      bodySmall: body(base.bodySmall, 12.5, FontWeight.w400, color: scheme.onSurfaceVariant),
      labelLarge: body(base.labelLarge, 14, FontWeight.w600),
      labelMedium: body(base.labelMedium, 12.5, FontWeight.w600),
      labelSmall: body(base.labelSmall, 11, FontWeight.w600, color: scheme.onSurfaceVariant),
    );
  }
}
