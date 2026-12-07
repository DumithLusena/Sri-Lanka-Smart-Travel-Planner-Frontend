import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/connectivity_service.dart';
import 'core/storage/image_cache_service.dart';
import 'core/theme/app_theme.dart';
import 'data/local/local_database.dart';
import 'data/repositories/ai_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/destination_repository.dart';
import 'data/repositories/trip_repository.dart';
import 'data/sync/sync_service.dart';
import 'providers/auth_provider.dart';
import 'providers/destination_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/trip_provider.dart';
import 'screens/root_gate.dart';

class AppDependencies {
  const AppDependencies({
    required this.local,
    required this.apiClient,
    required this.connectivity,
    required this.sync,
    required this.images,
    required this.authRepository,
    required this.destinationRepository,
    required this.tripRepository,
    required this.aiRepository,
  });

  final LocalDatabase local;
  final ApiClient apiClient;
  final ConnectivityService connectivity;
  final SyncService sync;
  final ImageCacheService images;
  final AuthRepository authRepository;
  final DestinationRepository destinationRepository;
  final TripRepository tripRepository;
  final AiRepository aiRepository;

  Future<void> dispose() async {
    try {
      await sync.close();
    } finally {
      sync.dispose();
      connectivity.dispose();
      apiClient.close();
      await local.close();
    }
  }
}

class TravelPlannerApp extends StatefulWidget {
  const TravelPlannerApp({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<TravelPlannerApp> createState() => _TravelPlannerAppState();
}

class _TravelPlannerAppState extends State<TravelPlannerApp> {
  @override
  void dispose() {
    unawaited(widget.deps.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return MultiProvider(
      providers: [
        Provider<LocalDatabase>.value(value: deps.local),
        Provider<ApiClient>.value(value: deps.apiClient),
        Provider<ImageCacheService>.value(value: deps.images),
        Provider<AuthRepository>.value(value: deps.authRepository),
        Provider<DestinationRepository>.value(
            value: deps.destinationRepository),
        Provider<TripRepository>.value(value: deps.tripRepository),
        Provider<AiRepository>.value(value: deps.aiRepository),
        ChangeNotifierProvider<ConnectivityService>.value(
            value: deps.connectivity),
        ChangeNotifierProvider<SyncService>.value(value: deps.sync),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(
            dao: deps.local.settings,
            apiClient: deps.apiClient,
            connectivity: deps.connectivity,
          ),
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (context) {
            final auth = AuthProvider(
              repository: deps.authRepository,
              sync: deps.sync,
              settings: context.read<SettingsProvider>(),
            );
            deps.apiClient.onUnauthorized = auth.handleUnauthorized;
            return auth;
          },
        ),
        ChangeNotifierProvider<DestinationProvider>(
          create: (context) => DestinationProvider(
            repository: deps.destinationRepository,
            sync: deps.sync,
            auth: context.read<AuthProvider>(),
          ),
        ),
        ChangeNotifierProvider<TripProvider>(
          create: (context) => TripProvider(
            repository: deps.tripRepository,
            sync: deps.sync,
            auth: context.read<AuthProvider>(),
          ),
        ),
      ],
      child: Selector<SettingsProvider, ThemeMode>(
        selector: (_, s) => s.themeMode,
        builder: (context, themeMode, _) => MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeMode,
          home: const RootGate(),
        ),
      ),
    );
  }
}
