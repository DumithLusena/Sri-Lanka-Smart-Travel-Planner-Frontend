import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/budget/budget_screen.dart';
import 'providers/trip_workspace.dart';
import 'providers/trip_provider.dart';
import 'data/models/trip.dart';
import 'data/models/expense.dart';

void main() {
  final workspace = FakeTripWorkspace();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TripWorkspace>.value(
          value: workspace,
        ),
        ChangeNotifierProvider<TripProvider>(
          create: (_) => FakeTripProvider(),
        ),
      ],
      child: const BudgetTestApp(),
    ),
  );
}

class BudgetTestApp extends StatelessWidget {
  const BudgetTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
      ),
      home: const BudgetScreen(),
    );
  }
}

class FakeTripWorkspace extends ChangeNotifier
    implements TripWorkspace {

  final DateTime today = DateTime.now();

  late Trip _trip = Trip(
    id: 'test-trip-001',
    title: 'Ella Adventure',
    description: 'Test trip',
    startLocation: 'Colombo',
    startDate: DateTime.now(),
    endDate: DateTime.now().add(const Duration(days: 5)),
    travellers: 2,
    budget: 50000,
    currency: 'LKR',
  );

  late List<Expense> _expenses = [
    Expense(
      id: 'expense-001',
      tripId: 'test-trip-001',
      category: ExpenseCategory.food,
      title: 'Lunch',
      amount: 2500,
      expenseDate: today,
      notes: 'Restaurant',
    ),
    Expense(
      id: 'expense-002',
      tripId: 'test-trip-001',
      category: ExpenseCategory.transport,
      title: 'Train ticket',
      amount: 1500,
      expenseDate: today,
    ),
    Expense(
      id: 'expense-003',
      tripId: 'test-trip-001',
      category: ExpenseCategory.accommodation,
      title: 'Hotel',
      amount: 8000,
      expenseDate: today.subtract(const Duration(days: 1)),
    ),
    Expense(
      id: 'expense-004',
      tripId: 'test-trip-001',
      category: ExpenseCategory.activities,
      title: 'Adventure activity',
      amount: 3500,
      expenseDate: today.subtract(const Duration(days: 1)),
    ),
  ];

  @override
  Trip? get trip => _trip;

  @override
  bool get loading => false;

  @override
  List<Expense> get expenses => List.unmodifiable(_expenses);

  @override
  BudgetSummary? get budget =>
      BudgetSummary.compute(_trip, _expenses);

  @override
  Future<void> load() async {
    notifyListeners();
  }

  @override
  Future<void> setBudget(double budget) async {
    _trip = _trip.copyWith(budget: budget);
    notifyListeners();
  }

  @override
  Future<void> saveExpense(
      Expense expense, {
        required bool isNew,
      }) async {
    if (isNew) {
      _expenses.add(expense);
    } else {
      final index = _expenses.indexWhere(
            (e) => e.id == expense.id,
      );

      if (index != -1) {
        _expenses[index] = expense;
      }
    }

    notifyListeners();
  }

  @override
  Future<void> deleteExpense(Expense expense) async {
    _expenses.removeWhere((e) => e.id == expense.id);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeTripProvider extends ChangeNotifier
    implements TripProvider {

  @override
  Future<void> load() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}
