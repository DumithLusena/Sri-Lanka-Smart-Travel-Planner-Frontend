import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sri_lanka_travel_planner/core/network/api_client.dart';
import 'package:sri_lanka_travel_planner/core/network/connectivity_service.dart';
import 'package:sri_lanka_travel_planner/data/local/local_database.dart';
import 'package:sri_lanka_travel_planner/data/models/user.dart';
import 'package:sri_lanka_travel_planner/data/repositories/auth_repository.dart';
import 'package:sri_lanka_travel_planner/data/sync/sync_service.dart';
import 'package:sri_lanka_travel_planner/providers/auth_provider.dart';
import 'package:sri_lanka_travel_planner/providers/settings_provider.dart';

class _FakeAuthRepository implements AuthRepository {
  AppUser? restoredUser;

  static const user = AppUser(
    id: 1,
    fullName: 'Test User',
    email: 'test@example.com',
  );

  @override
  Future<AppUser?> restoreSession() async => restoredUser;

  @override
  Future<AppUser> login(String email, String password) async => user;

  @override
  Future<void> register(
    String fullName,
    String email,
    String phone,
    String password, {
    File? avatar,
  }) async {}

  @override
  Future<void> logout() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSyncService implements SyncService {
  int enableCount = 0;
  int disableCount = 0;

  @override
  Future<void> enable() async {
    enableCount++;
  }

  @override
  Future<void> disable() async {
    disableCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AuthFixture {
  _AuthFixture(
    this.local,
    this.api,
    this.connectivity,
    this.settings,
    this.repository,
    this.sync,
    this.auth,
  );

  final LocalDatabase local;
  final ApiClient api;
  final ConnectivityService connectivity;
  final SettingsProvider settings;
  final _FakeAuthRepository repository;
  final _FakeSyncService sync;
  final AuthProvider auth;

  static Future<_AuthFixture> create() async {
    sqfliteFfiInit();
    final local = await LocalDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final api = ApiClient(
      baseUrl: 'http://test/api',
      tokenProvider: () async => null,
      httpClient:
          MockClient((_) async => throw StateError('Unexpected request')),
    );
    final connectivity = ConnectivityService(baseUrl: () => api.baseUrl);
    final settings = SettingsProvider(
      dao: local.settings,
      apiClient: api,
      connectivity: connectivity,
    );
    await settings.load();
    final repository = _FakeAuthRepository();
    final sync = _FakeSyncService();
    final auth = AuthProvider(
      repository: repository,
      sync: sync,
      settings: settings,
    );
    return _AuthFixture(
      local,
      api,
      connectivity,
      settings,
      repository,
      sync,
      auth,
    );
  }

  Future<void> dispose() async {
    auth.dispose();
    settings.dispose();
    connectivity.dispose();
    api.close();
    await local.close();
  }
}

void main() {
  late _AuthFixture fixture;

  setUp(() async {
    fixture = await _AuthFixture.create();
  });

  tearDown(() async {
    await fixture.dispose();
  });

  test('continueAsGuest persists guest status without enabling sync', () async {
    await fixture.auth.continueAsGuest();

    expect(fixture.auth.status, AuthStatus.guest);
    expect(fixture.auth.isGuest, isTrue);
    expect(fixture.auth.isAuthenticated, isFalse);
    expect(fixture.auth.user, isNull);
    expect(fixture.settings.guestMode, isTrue);
    expect(fixture.sync.enableCount, 0);
    expect(fixture.sync.disableCount, 1);
    fixture.auth.handleUnauthorized();
    expect(fixture.auth.status, AuthStatus.guest);
    expect(fixture.auth.takeNotice(), isNull);
  });

  test('init restores a persisted guest session', () async {
    await fixture.auth.continueAsGuest();
    final reloadedSettings = SettingsProvider(
      dao: fixture.local.settings,
      apiClient: fixture.api,
      connectivity: fixture.connectivity,
    );
    await reloadedSettings.load();
    final restoredAuth = AuthProvider(
      repository: fixture.repository,
      sync: fixture.sync,
      settings: reloadedSettings,
    );

    await restoredAuth.init();

    expect(restoredAuth.status, AuthStatus.guest);
    expect(fixture.sync.enableCount, 0);
    restoredAuth.dispose();
    reloadedSettings.dispose();
  });

  test('login, guest registration and logout clear the persisted guest flag',
      () async {
    await fixture.auth.continueAsGuest();
    expect(
      await fixture.auth.login('test@example.com', 'password'),
      isTrue,
    );
    expect(fixture.auth.status, AuthStatus.authenticated);
    expect(fixture.settings.guestMode, isFalse);

    await fixture.auth.logout();
    expect(fixture.auth.status, AuthStatus.unauthenticated);
    expect(fixture.settings.guestMode, isFalse);

    await fixture.auth.continueAsGuest();
    expect(
      await fixture.auth.register(
          'Test User', 'test@example.com', '0771234567', 'password'),
      isTrue,
    );
    expect(fixture.auth.status, AuthStatus.authenticated);
    expect(fixture.settings.guestMode, isFalse);
  });
}
