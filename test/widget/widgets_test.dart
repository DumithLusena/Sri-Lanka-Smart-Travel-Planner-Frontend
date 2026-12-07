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
import 'package:sri_lanka_travel_planner/data/models/expense.dart';
import 'package:sri_lanka_travel_planner/data/models/trip.dart';
import 'package:sri_lanka_travel_planner/data/remote/remote_apis.dart';
import 'package:sri_lanka_travel_planner/data/repositories/auth_repository.dart';
import 'package:sri_lanka_travel_planner/data/sync/sync_service.dart';
import 'package:sri_lanka_travel_planner/providers/auth_provider.dart';
import 'package:sri_lanka_travel_planner/providers/settings_provider.dart';
import 'package:sri_lanka_travel_planner/screens/auth/login_screen.dart';
import 'package:sri_lanka_travel_planner/widgets/budget_summary_card.dart';
import 'package:sri_lanka_travel_planner/widgets/custom_bottom_navigation.dart';
import 'package:sri_lanka_travel_planner/widgets/empty_state.dart';
import 'package:sri_lanka_travel_planner/widgets/login_required_view.dart';

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: child));

void main() {
  testWidgets('EmptyState shows its message and runs the action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(wrap(EmptyState(
      icon: Icons.luggage_outlined,
      title: 'No trips',
      message: 'Create one',
      actionLabel: 'New trip',
      onAction: () => tapped = true,
    )));
    expect(find.text('No trips'), findsOneWidget);
    await tester.tap(find.text('New trip'));
    expect(tapped, isTrue);
  });

  testWidgets('bottom navigation exposes five tabs with a central AI action', (tester) async {
    int? tappedIndex;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(bottomNavigationBar: CustomBottomNavigation(currentIndex: 0, onTap: (i) => tappedIndex = i)),
    ));
    for (final label in ['Explore', 'My Trips', 'AI Planner', 'Saved', 'Profile']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('AI Planner'));
    expect(tappedIndex, 2);
    await tester.tap(find.text('Saved'));
    expect(tappedIndex, 3);
  });

  testWidgets('login-required screen renders login and create-account actions', (tester) async {
    await tester.pumpWidget(wrap(const LoginRequiredView()));
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Login required'), findsOneWidget);
  });

  testWidgets('budget card warns when over budget', (tester) async {
    final trip = Trip(id: 't', title: 'x', startDate: DateTime(2027, 1, 1), endDate: DateTime(2027, 1, 2), budget: 1000);
    final summary = BudgetSummary.compute(trip, [
      Expense(id: 'e', tripId: 't', category: ExpenseCategory.food, title: 'Feast', amount: 1500, expenseDate: DateTime(2027, 1, 1)),
    ]);
    await tester.pumpWidget(wrap(BudgetSummaryCard(summary: summary, onEditBudget: () {}, compact: true)));
    expect(find.text('over budget'), findsOneWidget);
    expect(find.textContaining('exceeded'), findsOneWidget);
    expect(find.text('LKR 500'), findsOneWidget);
  });

  testWidgets('login form validates email and password before calling the API', (tester) async {
    sqfliteFfiInit();
    final local = (await tester.runAsync(() => LocalDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    var apiCalls = 0;
    final api = ApiClient(
      baseUrl: 'http://test/api',
      tokenProvider: () async => null,
      httpClient: MockClient((_) async {
        apiCalls++;
        return http.Response('{}', 500);
      }),
    );
    final connectivity = ConnectivityService(baseUrl: () => api.baseUrl, client: MockClient((_) async => http.Response('', 503)));
    final sync = SyncService(local: local, api: SyncApi(api), connectivity: connectivity);
    final settings = SettingsProvider(dao: local.settings, apiClient: api, connectivity: connectivity);
    final auth = AuthProvider(
      repository: AuthRepository(api: AuthApi(api), tokens: MemoryTokenStorage(), local: local),
      sync: sync,
      settings: settings,
    );

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
    ));
    await tester.pump();

    expect(find.text('Continue as guest'), findsOneWidget);
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(apiCalls, 0, reason: 'invalid forms never reach the server');

    sync.dispose();
    connectivity.dispose();
    await tester.runAsync(() => local.close());
  });
}
