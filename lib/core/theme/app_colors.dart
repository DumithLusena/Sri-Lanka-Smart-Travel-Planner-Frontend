import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color deepTeal = Color(0xFF087E70);
  static const Color tealLight = Color(0xFF4FB3A4);
  static const Color tealDark = Color(0xFF05584E);
  static const Color warmAmber = Color(0xFFE9A23B);
  static const Color amberDark = Color(0xFFB8761A);
  static const Color lightBackground = Color(0xFFF4F6F2);
  static const Color darkBackground = Color(0xFF121E1C);
  static const Color darkSurface = Color(0xFF1B2A27);
  static const Color darkSurfaceHigh = Color(0xFF243633);
  static const Color white = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF14211F);
  static const Color inkMuted = Color(0xFF5B6B68);

  static const Color success = Color(0xFF2E8B57);
  static const Color warning = Color(0xFFE9A23B);
  static const Color danger = Color(0xFFC6402F);

  static const List<Color> chart = [
    Color(0xFF087E70),
    Color(0xFFE9A23B),
    Color(0xFF3D7FC4),
    Color(0xFFB65FB0),
    Color(0xFF8A9A97),
  ];

  static const LinearGradient heroOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x22000000), Color(0xCC0B1715)],
    stops: [0.35, 0.6, 1.0],
  );

  static LinearGradient categoryGradient(String slug) {
    const map = {
      'cultural-heritage': [Color(0xFF8C5A2B), Color(0xFFE9A23B)],
      'beaches-coast': [Color(0xFF0A7E8C), Color(0xFF7FD1C7)],
      'hill-country': [Color(0xFF2F6B3A), Color(0xFF9CC77E)],
      'wildlife-safari': [Color(0xFF6B5A2B), Color(0xFFC9A35B)],
      'nature-rainforest': [Color(0xFF145A45), Color(0xFF4FB3A4)],
      'adventure': [Color(0xFF7A3B2E), Color(0xFFE07B4F)],
      'city-life': [Color(0xFF2D3E66), Color(0xFF6E8BD1)],
    };
    final colors = map[slug] ?? const [deepTeal, tealLight];
    return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors);
  }
}
