import '../../core/utils/formatters.dart';
import 'json_utils.dart';
import 'trip.dart';

enum ExpenseCategory { accommodation, food, transport, activities, other }

extension ExpenseCategoryX on ExpenseCategory {
  String get apiName => name;

  String get label => switch (this) {
        ExpenseCategory.accommodation => 'Accommodation',
        ExpenseCategory.food => 'Food',
        ExpenseCategory.transport => 'Transport',
        ExpenseCategory.activities => 'Activities',
        ExpenseCategory.other => 'Other',
      };

  static ExpenseCategory parse(String? value) =>
      ExpenseCategory.values.firstWhere((c) => c.name == value, orElse: () => ExpenseCategory.other);
}

class Expense {
  const Expense({
    required this.id,
    required this.tripId,
    required this.category,
    required this.title,
    required this.amount,
    required this.expenseDate,
    this.notes,
    this.version = 0,
  });

  final String id;
  final String tripId;
  final ExpenseCategory category;
  final String title;
  final double amount;
  final DateTime expenseDate;
  final String? notes;
  final int version;

  Expense copyWith({
    ExpenseCategory? category,
    String? title,
    double? amount,
    DateTime? expenseDate,
    String? notes,
    int? version,
  }) =>
      Expense(
        id: id,
        tripId: tripId,
        category: category ?? this.category,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        expenseDate: expenseDate ?? this.expenseDate,
        notes: notes ?? this.notes,
        version: version ?? this.version,
      );

  Map<String, dynamic> toApiJson() => {
        'category': category.apiName,
        'title': title,
        'amount': amount,
        'expenseDate': Formatters.isoDate(expenseDate),
        'notes': notes,
      };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'].toString(),
        tripId: json['tripId'].toString(),
        category: ExpenseCategoryX.parse(json['category']?.toString()),
        title: json['title']?.toString() ?? '',
        amount: asDouble(json['amount']),
        expenseDate: Formatters.parseIsoDate(json['expenseDate']?.toString()) ?? DateTime.now(),
        notes: asStringOrNull(json['notes']),
        version: asInt(json['version']),
      );

  Map<String, Object?> toDb() => {
        'id': id,
        'trip_id': tripId,
        'category': category.apiName,
        'title': title,
        'amount': amount,
        'expense_date': Formatters.isoDate(expenseDate),
        'notes': notes,
        'version': version,
      };

  factory Expense.fromDb(Map<String, Object?> row) => Expense(
        id: row['id'] as String,
        tripId: row['trip_id'] as String,
        category: ExpenseCategoryX.parse(row['category'] as String?),
        title: row['title'] as String,
        amount: asDouble(row['amount']),
        expenseDate: Formatters.parseIsoDate(row['expense_date'] as String?) ?? DateTime.now(),
        notes: row['notes'] as String?,
        version: asInt(row['version']),
      );
}

class BudgetSummary {
  const BudgetSummary({
    required this.budget,
    required this.currency,
    required this.totalSpent,
    required this.byCategory,
    required this.byDate,
    required this.tripDays,
    required this.elapsedDays,
  });

  final double budget;
  final String currency;
  final double totalSpent;
  final Map<ExpenseCategory, double> byCategory;
  final Map<DateTime, double> byDate;
  final int tripDays;
  final int elapsedDays;

  double get remaining => _round(budget - totalSpent);
  bool get hasBudget => budget > 0;
  bool get isOverBudget => hasBudget && totalSpent > budget;

  double? get usedFraction => hasBudget ? totalSpent / budget : null;

  double? get dailyBudget => hasBudget ? _round(budget / tripDays) : null;
  double? get averageDailySpend => elapsedDays > 0 ? _round(totalSpent / elapsedDays) : null;

  double percentOfSpend(ExpenseCategory c) =>
      totalSpent > 0 ? _round(((byCategory[c] ?? 0) / totalSpent) * 100) : 0;

  BudgetHealth get health {
    final f = usedFraction;
    if (f == null) return BudgetHealth.noBudget;
    if (f > 1) return BudgetHealth.over;
    if (f >= 0.8) return BudgetHealth.warning;
    return BudgetHealth.healthy;
  }

  static double _round(double v) => (v * 100).roundToDouble() / 100;

  static BudgetSummary compute(Trip trip, List<Expense> expenses, {DateTime? today}) {
    final now = Formatters.dateOnly(today ?? DateTime.now());
    final byCategory = {for (final c in ExpenseCategory.values) c: 0.0};
    final byDate = <DateTime, double>{};
    var total = 0.0;
    for (final e in expenses) {
      total += e.amount;
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
      final d = Formatters.dateOnly(e.expenseDate);
      byDate[d] = (byDate[d] ?? 0) + e.amount;
    }
    final start = Formatters.dateOnly(trip.startDate);
    final end = Formatters.dateOnly(trip.endDate);
    final tripDays = Formatters.daysInclusive(start, end);
    final int elapsed;
    if (now.isBefore(start)) {
      elapsed = 0;
    } else if (now.isAfter(end)) {
      elapsed = tripDays;
    } else {
      elapsed = Formatters.daysInclusive(start, now);
    }
    final sortedDates = byDate.keys.toList()..sort();
    return BudgetSummary(
      budget: trip.budget,
      currency: trip.currency,
      totalSpent: _round(total),
      byCategory: byCategory.map((k, v) => MapEntry(k, _round(v))),
      byDate: {for (final d in sortedDates) d: _round(byDate[d]!)},
      tripDays: tripDays,
      elapsedDays: elapsed,
    );
  }
}

enum BudgetHealth { noBudget, healthy, warning, over }
