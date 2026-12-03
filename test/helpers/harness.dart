import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sri_lanka_travel_planner/core/network/api_client.dart';
import 'package:sri_lanka_travel_planner/core/network/connectivity_service.dart';
import 'package:sri_lanka_travel_planner/core/storage/token_storage.dart';
import 'package:sri_lanka_travel_planner/data/local/local_database.dart';
import 'package:sri_lanka_travel_planner/data/remote/remote_apis.dart';
import 'package:sri_lanka_travel_planner/data/repositories/destination_repository.dart';
import 'package:sri_lanka_travel_planner/data/repositories/trip_repository.dart';
import 'package:sri_lanka_travel_planner/data/sync/sync_service.dart';
import 'fake_server.dart';

class Harness {
  Harness._(this.server, this.local, this.api, this.connectivity, this.sync, this.trips, this.destinations);

  final FakeServer server;
  final LocalDatabase local;
  final ApiClient api;
  final ConnectivityService connectivity;
  final SyncService sync;
  final TripRepository trips;
  final DestinationRepository destinations;

  static bool _ffiReady = false;

  static Future<Harness> create({bool online = true}) async {
    if (!_ffiReady) {
      sqfliteFfiInit();
      _ffiReady = true;
    }
    final server = FakeServer()..online = online;
    final local = await LocalDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final tokens = MemoryTokenStorage();
    await tokens.write('test-token');
    final api = ApiClient(baseUrl: 'http://test/api', tokenProvider: tokens.read, httpClient: server.client);
    final connectivity = ConnectivityService(baseUrl: () => api.baseUrl, client: server.client);
    api.onReachability = connectivity.report;
    await connectivity.probe();
    final sync = SyncService(local: local, api: SyncApi(api), connectivity: connectivity);
    await sync.enable();
    await sync.syncNow();
    return Harness._(
      server,
      local,
      api,
      connectivity,
      sync,
      TripRepository(api: TripApi(api), local: local, sync: sync, connectivity: connectivity),
      DestinationRepository(api: DestinationApi(api), local: local, sync: sync, connectivity: connectivity),
    );
  }

  Future<void> goOffline() async {
    server.online = false;
    await connectivity.probe();
  }

  Future<void> goOnline() async {
    server.online = true;
    await connectivity.probe();
  }

  Future<void> dispose() async {
    await sync.waitForIdle();
    sync.dispose();
    connectivity.dispose();
    await local.close();
  }
}
