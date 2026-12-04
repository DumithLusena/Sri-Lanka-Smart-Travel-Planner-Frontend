import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/core/theme/app_colors.dart';
import 'package:sri_lanka_travel_planner/core/theme/app_theme.dart';

double _luminance(Color c) => c.computeLuminance();
double contrast(Color a, Color b) {
  final l1 = _luminance(a), l2 = _luminance(b);
  final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('light and dark themes use the brand palette and typography', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();
    expect(light.colorScheme.primary, AppColors.deepTeal);
    expect(light.scaffoldBackgroundColor, AppColors.lightBackground);
    expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);
    expect(light.textTheme.headlineMedium!.fontFamily, AppTheme.headingFont);
    expect(light.textTheme.bodyMedium!.fontFamily, AppTheme.bodyFont);
    expect(dark.brightness, Brightness.dark);
  });

  test('key colour pairs meet WCAG AA contrast (4.5:1)', () {
    expect(contrast(AppColors.deepTeal, AppColors.white), greaterThan(4.5));
    expect(contrast(AppColors.ink, AppColors.warmAmber), greaterThan(4.5));
    expect(contrast(AppColors.ink, AppColors.lightBackground), greaterThan(4.5));
    expect(contrast(const Color(0xFFE6EEEC), AppColors.darkBackground), greaterThan(4.5));
  });
}
