import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'providers/settings_provider.dart';
import 'providers/auth_provider.dart';
import 'core/config/app_config.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => FakeSettingsProvider(),
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => FakeAuthProvider(),
        ),
      ],
      child: const TravelPlannerApp(),
    ),
  );
}

class TravelPlannerApp extends StatelessWidget {
  const TravelPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const SplashTest(),
    );
  }
}

class SplashTest extends StatefulWidget {
  const SplashTest({super.key});

  @override
  State<SplashTest> createState() => _SplashTestState();
}

class _SplashTestState extends State<SplashTest> {
  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const OnboardingScreen(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const SplashScreen();
  }
}

class FakeSettingsProvider extends ChangeNotifier implements SettingsProvider {
  bool _onboardingSeen = false;

  @override
  bool get onboardingSeen => _onboardingSeen;

  @override
  Future<void> completeOnboarding() async {
    _onboardingSeen = true;
    notifyListeners();
  }

  @override
  String get apiBaseUrl => AppConfig.defaultApiBaseUrl;

  @override
  bool get usingCustomApiUrl => false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  bool _busy = false;
  String? _error;

  @override
  bool get busy => _busy;

  @override
  String? get error => _error;

  @override
  Map<String, String> get fieldErrors => {};

  @override
  String? takeNotice() => null;

  @override
  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  Future<bool> login(String email, String password) async {
    return false;
  }

  @override
  Future<bool> register(
    String fullName,
    String email,
    String password,
  ) async {
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}
