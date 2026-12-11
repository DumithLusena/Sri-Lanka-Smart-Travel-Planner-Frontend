import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sri_lanka_travel_planner/core/network/api_client.dart';
import 'package:sri_lanka_travel_planner/core/network/connectivity_service.dart';
import 'package:sri_lanka_travel_planner/core/storage/token_storage.dart';
import 'package:sri_lanka_travel_planner/core/theme/app_theme.dart';
import 'package:sri_lanka_travel_planner/data/local/local_database.dart';
import 'package:sri_lanka_travel_planner/data/remote/remote_apis.dart';
import 'package:sri_lanka_travel_planner/data/repositories/auth_repository.dart';
import 'package:sri_lanka_travel_planner/data/sync/sync_service.dart';
import 'package:sri_lanka_travel_planner/providers/auth_provider.dart';
import 'package:sri_lanka_travel_planner/providers/settings_provider.dart';
import 'package:sri_lanka_travel_planner/screens/auth/login_screen.dart';
import 'package:sri_lanka_travel_planner/screens/auth/register_screen.dart';

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) respond;
  late Future<void> Function() cleanUp;

  http.Response ok() => http.Response('{"success":true,"data":{}}', 200);

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    sqfliteFfiInit();
    requests = [];
    respond = (_) async => ok();
    final local = (await tester.runAsync(() => LocalDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    final api = ApiClient(
      baseUrl: 'http://test/api',
      tokenProvider: () async => null,
      httpClient: MockClient((request) {
        requests.add(request);
        return respond(request);
      }),
    );
    final connectivity = ConnectivityService(
        baseUrl: () => api.baseUrl,
        client: MockClient((_) async => http.Response('', 503)));
    final sync = SyncService(
        local: local, api: SyncApi(api), connectivity: connectivity);
    final settings = SettingsProvider(
        dao: local.settings, apiClient: api, connectivity: connectivity);
    final auth = AuthProvider(
      repository: AuthRepository(
          api: AuthApi(api), tokens: MemoryTokenStorage(), local: local),
      sync: sync,
      settings: settings,
    );
    cleanUp = () async {
      sync.dispose();
      connectivity.dispose();
      await tester.runAsync(() => local.close());
    };
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: screen),
    ));
    await tester.pump();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  testWidgets('resets a forgotten password and returns to login',
      (tester) async {
    await pumpScreen(tester, const LoginScreen());
    await tester.enterText(field('Email'), 'test@example.com');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    respond = (_) async => http.Response(
        '{"success":false,"error":{"code":"EMAIL_NOT_FOUND","message":"No account was found with this email"}}',
        404);
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.text('No account was found with this email'), findsOneWidget);

    respond = (_) async => ok();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/api/forgot-password');
    expect(find.textContaining('Resend code in'), findsOneWidget);

    expect(find.textContaining('Code expires in'), findsOneWidget);
    expect(field('New password'), findsNothing);

    await tester.enterText(field('Reset code'), '123');
    await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
    await tester.pump();
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(requests, hasLength(2));

    respond = (_) async => http.Response(
        '{"success":false,"error":{"code":"INVALID_RESET_CODE","message":"The code is incorrect"}}',
        400);
    await tester.enterText(field('Reset code'), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
    await tester.pumpAndSettle();
    expect(find.text('The code is incorrect'), findsOneWidget);

    expect(field('New password'), findsNothing);

    respond = (_) async =>
        http.Response('{"success":true,"data":{"resetToken":"token-1"}}', 200);
    await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/api/verify-reset-code');

    await tester.enterText(field('New password'), 'Brandnew456');
    await tester.enterText(field('Confirm new password'), 'Different456');
    await tester.tap(find.widgetWithText(FilledButton, 'Reset password'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    respond = (_) async => ok();
    await tester.enterText(field('Confirm new password'), 'Brandnew456');
    await tester.tap(find.widgetWithText(FilledButton, 'Reset password'));
    await tester.pumpAndSettle();
    expect(jsonDecode(requests.last.body), {
      'resetToken': 'token-1',
      'newPassword': 'Brandnew456',
    });
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    expect(find.text('Password updated. Please log in.'), findsOneWidget);
    await cleanUp();
  });

  testWidgets('registering requires a mobile number', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    await tester.enterText(field('Full name'), 'Test User');
    await tester.enterText(field('Email'), 'test@example.com');
    await tester.enterText(field('Password'), 'Travel123');
    await tester.enterText(field('Confirm password'), 'Travel123');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();

    expect(find.text('Mobile number is required'), findsOneWidget);
    expect(requests, isEmpty);
    await cleanUp();
  });
}
