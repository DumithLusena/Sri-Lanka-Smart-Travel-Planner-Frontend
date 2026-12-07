import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/connectivity_service.dart';
import 'core/storage/image_cache_service.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'data/local/local_database.dart';
import 'data/remote/remote_apis.dart';
import 'data/repositories/ai_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/destination_repository.dart';
import 'data/repositories/trip_repository.dart';
import 'data/sync/sync_service.dart';
import 'providers/auth_provider.dart';
import 'providers/destination_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/trip_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AppBootstrap());
}

class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late final Future<_AppServices> _servicesFuture = _createServices();
  _AppServices? _services;

  Future<_AppServices> _createServices() async {
    final local = await LocalDatabase.open();
    final tokens = SecureTokenStorage();
    final api = ApiClient(
      baseUrl: AppConfig.defaultApiBaseUrl,
      tokenProvider: tokens.read,
    );
    final connectivity = ConnectivityService(baseUrl: () => api.baseUrl);
    api.onReachability = connectivity.report;

    final sync = SyncService(
      local: local,
      api: SyncApi(api),
      connectivity: connectivity,
    );
    final authRepository = AuthRepository(
      api: AuthApi(api),
      tokens: tokens,
      local: local,
    );
    final destinationRepository = DestinationRepository(
      api: DestinationApi(api),
      local: local,
      sync: sync,
      connectivity: connectivity,
    );
    final tripRepository = TripRepository(
      api: TripApi(api),
      local: local,
      sync: sync,
      connectivity: connectivity,
    );
    final aiRepository = AiRepository(
      api: AiApi(api),
      connectivity: connectivity,
    );

    final settings = SettingsProvider(
      dao: local.settings,
      apiClient: api,
      connectivity: connectivity,
    );
    final auth = AuthProvider(
      repository: authRepository,
      sync: sync,
      settings: settings,
    );
    api.onUnauthorized = auth.handleUnauthorized;
    final destinations = DestinationProvider(
      repository: destinationRepository,
      sync: sync,
      auth: auth,
    );
    final trips = TripProvider(
      repository: tripRepository,
      sync: sync,
      auth: auth,
    );
    final images = ImageCacheService(dao: local.images);

    final services = _AppServices(
      local: local,
      api: api,
      connectivity: connectivity,
      sync: sync,
      authRepository: authRepository,
      destinationRepository: destinationRepository,
      tripRepository: tripRepository,
      aiRepository: aiRepository,
      auth: auth,
      settings: settings,
      destinations: destinations,
      trips: trips,
      images: images,
    );
    _services = services;

    await settings.load();
    unawaited(connectivity.probe());
    await auth.init();
    await destinations.load(refresh: false);
    if (auth.canUseAccountFeatures) await trips.load();
    return services;
  }

  @override
  void dispose() {
    final services = _services;
    if (services != null) {
      unawaited(services.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AppServices>(
      future: _servicesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            home: _StartupError(error: snapshot.error!),
          );
        }
        if (!snapshot.hasData) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            home: const SplashScreen(),
          );
        }

        final services = snapshot.data!;
        return MultiProvider(
          providers: [
            Provider<LocalDatabase>.value(value: services.local),
            Provider<ApiClient>.value(value: services.api),
            ChangeNotifierProvider<ConnectivityService>.value(
                value: services.connectivity),
            ChangeNotifierProvider<SyncService>.value(value: services.sync),
            Provider<ImageCacheService>.value(value: services.images),
            Provider<AuthRepository>.value(value: services.authRepository),
            Provider<DestinationRepository>.value(
                value: services.destinationRepository),
            Provider<TripRepository>.value(value: services.tripRepository),
            Provider<AiRepository>.value(value: services.aiRepository),
            ChangeNotifierProvider<AuthProvider>.value(value: services.auth),
            ChangeNotifierProvider<SettingsProvider>.value(
                value: services.settings),
            ChangeNotifierProvider<DestinationProvider>.value(
                value: services.destinations),
            ChangeNotifierProvider<TripProvider>.value(value: services.trips),
          ],
          child: _TravelPlannerApp(
            onboardingSeen: services.settings.onboardingSeen,
          ),
        );
      },
    );
  }
}

class _TravelPlannerApp extends StatelessWidget {
  const _TravelPlannerApp({required this.onboardingSeen});

  final bool onboardingSeen;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppConfig.appName,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      home: _AuthGate(onboardingSeen: onboardingSeen),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.onboardingSeen});

  final bool onboardingSeen;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late bool _onboardingSeen = widget.onboardingSeen;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.status == AuthStatus.unknown) {
      return const SplashScreen();
    }
    if (auth.isAuthenticated || auth.isGuest) {
      _onboardingSeen = context.read<SettingsProvider>().onboardingSeen;
      return const MainShell();
    }
    return _onboardingSeen ? const LoginScreen() : const OnboardingScreen();
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('App startup failed:\n$error'),
        ),
      ),
    );
  }
}

class _AppServices {
  const _AppServices({
    required this.local,
    required this.api,
    required this.connectivity,
    required this.sync,
    required this.authRepository,
    required this.destinationRepository,
    required this.tripRepository,
    required this.aiRepository,
    required this.auth,
    required this.settings,
    required this.destinations,
    required this.trips,
    required this.images,
  });

  final LocalDatabase local;
  final ApiClient api;
  final ConnectivityService connectivity;
  final SyncService sync;
  final AuthRepository authRepository;
  final DestinationRepository destinationRepository;
  final TripRepository tripRepository;
  final AiRepository aiRepository;
  final AuthProvider auth;
  final SettingsProvider settings;
  final DestinationProvider destinations;
  final TripProvider trips;
  final ImageCacheService images;

  Future<void> dispose() async {
    auth.dispose();
    settings.dispose();
    destinations.dispose();
    trips.dispose();
    try {
      await sync.close();
    } finally {
      sync.dispose();
      connectivity.dispose();
      api.close();
      await local.close();
    }
  }
}
