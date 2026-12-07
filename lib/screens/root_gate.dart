import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/network/connectivity_service.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import 'auth/login_screen.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';
import 'splash_screen.dart';

class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final settings = context.read<SettingsProvider>();
    final auth = context.read<AuthProvider>();
    final connectivity = context.read<ConnectivityService>();
    final minimumSplash =
        Future<void>.delayed(const Duration(milliseconds: 1400));
    await settings.load();
    connectivity.start();
    await auth.init();
    await minimumSplash;
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    final onboardingSeen =
        context.select<SettingsProvider, bool>((s) => s.onboardingSeen);
    final status = context.select<AuthProvider, AuthStatus>((a) => a.status);

    final Widget child;
    if (!_ready) {
      child = const SplashScreen(key: ValueKey('splash'));
    } else if (!onboardingSeen) {
      child = const OnboardingScreen(key: ValueKey('onboarding'));
    } else if (status != AuthStatus.authenticated &&
        status != AuthStatus.guest) {
      child = const LoginScreen(key: ValueKey('login'));
    } else {
      child = const MainShell(key: ValueKey('shell'));
    }
    return AnimatedSwitcher(
        duration: const Duration(milliseconds: 400), child: child);
  }
}
