import 'package:flutter/material.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..forward();
  late final Animation<double> _scale =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
  late final Animation<double> _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1, curve: Curves.easeOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.tealDark, AppColors.deepTeal, Color(0xFF0E9A87)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              ScaleTransition(
                scale: _scale,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(Radii.xl),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.landscape_rounded,
                          size: 64, color: Colors.white),
                      Positioned(
                          top: 22,
                          right: 24,
                          child: Icon(Icons.wb_sunny_rounded,
                              size: 22, color: AppColors.warmAmber)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Spacing.xl),
              FadeTransition(
                opacity: _fade,
                child: Column(
                  children: [
                    Text('Sri Lanka',
                        style:
                            text.headlineLarge?.copyWith(color: Colors.white)),
                    Text('Smart Travel Planner',
                        style: text.titleMedium?.copyWith(
                            color: AppColors.warmAmber, letterSpacing: 1.1)),
                    const SizedBox(height: Spacing.md),
                    Text('Discover · Plan · Travel',
                        style: text.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8))),
                  ],
                ),
              ),
              const Spacer(flex: 3),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white),
              ),
              const SizedBox(height: Spacing.lg),
              Text('v${AppConfig.appVersion}',
                  style: text.labelSmall?.copyWith(color: Colors.white60)),
              const SizedBox(height: Spacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}
