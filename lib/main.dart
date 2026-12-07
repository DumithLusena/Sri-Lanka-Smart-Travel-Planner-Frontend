import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    final local = await LocalDatabase.open();
    final tokens = SecureTokenStorage();
    final apiClient = ApiClient(
      baseUrl: AppConfig.defaultApiBaseUrl,
      tokenProvider: tokens.read,
    );
    final connectivity = ConnectivityService(baseUrl: () => apiClient.baseUrl);
    apiClient.onReachability = connectivity.report;

    final sync = SyncService(
      local: local,
      api: SyncApi(apiClient),
      connectivity: connectivity,
    );

    final deps = AppDependencies(
      local: local,
      apiClient: apiClient,
      connectivity: connectivity,
      sync: sync,
      images: ImageCacheService(dao: local.images),
      authRepository: AuthRepository(
        api: AuthApi(apiClient),
        tokens: tokens,
        local: local,
      ),
      destinationRepository: DestinationRepository(
        api: DestinationApi(apiClient),
        local: local,
        sync: sync,
        connectivity: connectivity,
      ),
      tripRepository: TripRepository(
        api: TripApi(apiClient),
        local: local,
        sync: sync,
        connectivity: connectivity,
      ),
      aiRepository:
          AiRepository(api: AiApi(apiClient), connectivity: connectivity),
    );

    runApp(TravelPlannerApp(deps: deps));
  } catch (error, stackTrace) {
    debugPrint('App startup failed: $error\n$stackTrace');
    runApp(_StartupFailureApp(error: error));
  }
}

class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        appBar: AppBar(title: const Text('Unable to start')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText('App startup failed:\n$error'),
          ),
        ),
      ),
    );
  }
}
