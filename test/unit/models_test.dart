import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/data/models/ai_plan.dart';
import 'package:sri_lanka_travel_planner/data/models/destination.dart';
import 'package:sri_lanka_travel_planner/data/models/expense.dart';
import 'package:sri_lanka_travel_planner/data/models/itinerary.dart';
import 'package:sri_lanka_travel_planner/data/models/sync_models.dart';
import 'package:sri_lanka_travel_planner/data/models/trip.dart';

Trip trip({double budget = 10000}) => Trip(
  id: '00000000-0000-4000-8000-000000000001',
  title: 'Hill country',
  startDate: DateTime(2027, 1, 1),
  endDate: DateTime(2027, 1, 5),
  budget: budget,
  destinationIds: const [2, 5],
);

Expense expense(ExpenseCategory c, double amount, DateTime date) => Expense(
  id: 'e-$amount-${c.name}',
  tripId: trip().id,
  category: c,
  title: c.label,
  amount: amount,
  expenseDate: date,
);

void main() {
  group('Trip', () {
    test('derives status from dates', () {
      final t = trip();
      expect(t.statusOn(DateTime(2026, 12, 31)), TripStatus.upcoming);
      expect(t.statusOn(DateTime(2027, 1, 1, 23)), TripStatus.ongoing);
      expect(t.statusOn(DateTime(2027, 1, 5)), TripStatus.ongoing);
      expect(t.statusOn(DateTime(2027, 1, 6)), TripStatus.completed);
      expect(t.durationDays, 5);
      expect(t.daysUntilStart(DateTime(2026, 12, 25)), 7);
    });

    test('serialises for the API and SQLite consistently', () {
      final t = trip();
      final api = t.toApiJson();
      expect(api['startDate'], '2027-01-01');
      expect(api['destinationIds'], [2, 5]);
      final restored = Trip.fromDb(t.toDb());
      expect(restored.id, t.id);
      expect(restored.destinationIds, [2, 5]);
      expect(restored.startDate, t.startDate);
      final fromServer = Trip.fromJson({...api, 'id': t.id, 'version': 3, 'budget': '10000.50'});
      expect(fromServer.version, 3);
      expect(fromServer.budget, 10000.5);
      expect(fromServer.isSynced, isTrue);
    });
  });

  group('BudgetSummary', () {
    test('totals, remaining, categories, daily figures', () {
      final s = BudgetSummary.compute(
        trip(),
        [
          expense(ExpenseCategory.food, 3000, DateTime(2027, 1, 1)),
          expense(ExpenseCategory.food, 1000, DateTime(2027, 1, 2)),
          expense(ExpenseCategory.transport, 2000, DateTime(2027, 1, 2)),
        ],
        today: DateTime(2027, 1, 2),
      );
      expect(s.totalSpent, 6000);
      expect(s.remaining, 4000);
      expect(s.usedFraction, closeTo(0.6, 1e-9));
      expect(s.byCategory[ExpenseCategory.food], 4000);
      expect(s.byCategory[ExpenseCategory.accommodation], 0);
      expect(s.percentOfSpend(ExpenseCategory.transport), closeTo(33.33, 0.01));
      expect(s.elapsedDays, 2);
      expect(s.averageDailySpend, 3000);
      expect(s.dailyBudget, 2000);
      expect(s.byDate.keys.toList(), [DateTime(2027, 1, 1), DateTime(2027, 1, 2)]);
      expect(s.health, BudgetHealth.healthy);
    });

    test('flags warning and over-budget states', () {
      final warn = BudgetSummary.compute(trip(), [expense(ExpenseCategory.other, 8500, DateTime(2027, 1, 1))]);
      expect(warn.health, BudgetHealth.warning);
      final over = BudgetSummary.compute(trip(), [expense(ExpenseCategory.other, 12000, DateTime(2027, 1, 1))]);
      expect(over.isOverBudget, isTrue);
      expect(over.remaining, -2000);
      final none = BudgetSummary.compute(trip(budget: 0), const []);
      expect(none.health, BudgetHealth.noBudget);
      expect(none.usedFraction, isNull);
    });
  });

  group('Itinerary', () {
    test('groups activities into ordered days including empty days', () {
      final acts = [
        const ItineraryActivity(id: 'b', itineraryId: 'i', dayNumber: 1, position: 1, title: 'Lunch'),
        const ItineraryActivity(id: 'a', itineraryId: 'i', dayNumber: 1, position: 0, title: 'Climb', estimatedCost: 500),
        const ItineraryActivity(id: 'c', itineraryId: 'i', dayNumber: 3, position: 0, title: 'Train'),
      ];
      final days = ItineraryDay.group(acts, dayCount: 3, startDate: DateTime(2027, 1, 1));
      expect(days.map((d) => d.dayNumber), [1, 2, 3]);
      expect(days[0].activities.map((a) => a.id), ['a', 'b']);
      expect(days[1].activities, isEmpty);
      expect(days[2].date, DateTime(2027, 1, 3));
      expect(days[0].estimatedCost, 500);
    });

    test('activity round-trips through SQLite rows', () {
      const a = ItineraryActivity(
        id: 'x', itineraryId: 'i', dayNumber: 2, position: 3, title: 'Safari', startTime: '06:00',
        activityType: ActivityType.activity, isCompleted: true, destinationId: 8, estimatedCost: 25000,
      );
      final r = ItineraryActivity.fromDb(a.toDb());
      expect(r.isCompleted, isTrue);
      expect(r.activityType, ActivityType.activity);
      expect(r.destinationId, 8);
      expect(r.toApiJson()['activityType'], 'activity');
    });
  });

  group('AI plan', () {
    final json = {
      'source': 'ai',
      'model': 'gemini-test',
      'generatedAt': '2027-01-01T10:00:00.000Z',
      'plan': {
        'title': 'Hill country',
        'days': [
          {
            'dayNumber': 1,
            'date': '2027-01-01',
            'theme': 'Kandy',
            'activities': [
              {'position': 0, 'title': 'Temple of the Tooth', 'activityType': 'sightseeing', 'estimatedCost': 3000, 'destinationId': 6},
              {'position': 1, 'title': 'Dinner', 'activityType': 'not-a-type'},
            ],
          },
        ],
        'estimatedTotalCost': 3000,
        'disclaimer': 'AI-generated suggestion.',
        'warnings': ['Over budget'],
        'destinationIds': [6],
        'verified': false,
      },
    };

    test('parses the API response defensively', () {
      final r = AiPlanResult.fromJson(json);
      expect(r.isAi, isTrue);
      expect(r.plan.activityCount, 2);
      expect(r.plan.days.first.activities[1].activityType, ActivityType.activity);
      expect(r.plan.verified, isFalse);
      expect(r.plan.warnings, ['Over budget']);
    });

    test('converts to itinerary activities with fresh ids', () {
      final acts = AiPlanResult.fromJson(json).toActivities('it-1');
      expect(acts, hasLength(2));
      expect(acts.every((a) => a.itineraryId == 'it-1' && a.dayNumber == 1), isTrue);
      expect(acts.first.id, isNot(acts.last.id));
      expect(acts.first.destinationId, 6);
    });

    test('request serialisation omits empty optionals', () {
      final req = AiPlanRequest(
        startLocation: 'Colombo',
        startDate: DateTime(2027, 1, 1),
        endDate: DateTime(2027, 1, 3),
        travellers: 2,
        budget: 100000,
        interests: const ['tea'],
        travelStyle: 'comfort',
      );
      final m = req.toJson();
      expect(m.containsKey('preferredRegion'), isFalse);
      expect(m['endDate'], '2027-01-03');
      expect(req.days, 3);
      expect(req.withTemplateFallback().toJson()['allowTemplateFallback'], isTrue);
    });
  });

  test('destination search matches name, region, category and highlights', () {
    final d = Destination.fromJson({
      'id': 2,
      'name': 'Ella',
      'slug': 'ella',
      'province': 'Uva',
      'district': 'Badulla',
      'shortDescription': 'Hill town',
      'description': '',
      'highlights': ['Nine Arches Bridge'],
      'bestTimeToVisit': 'Jan-May',
      'recommendedDurationDays': 3,
      'avgDailyCostLkr': '18000.00',
      'latitude': 6.86,
      'longitude': 81.04,
      'rating': 4.8,
      'isFeatured': 1,
      'popularityScore': 97,
      'category': {'id': 3, 'name': 'Hill Country', 'slug': 'hill-country', 'icon': 'landscape'},
    });
    expect(d.isFeatured, isTrue);
    expect(d.avgDailyCostLkr, 18000);
    for (final q in ['ell', 'UVA', 'badulla', 'hill', 'arches', '']) {
      expect(d.matches(q), isTrue, reason: q);
    }
    expect(d.matches('beach'), isFalse);
  });

  test('sync operation push payload', () {
    final op = SyncOperation(
      opId: 'op-1',
      entity: SyncEntity.expense,
      action: SyncAction.update,
      entityId: 'e-1',
      parentId: 't-1',
      baseVersion: 2,
      data: const {'amount': 10},
      createdAt: DateTime.utc(2027, 1, 1),
    );
    final json = op.toPushJson();
    expect(json, containsPair('action', 'update'));
    expect(json, containsPair('baseVersion', 2));
    expect(json['clientTimestamp'], '2027-01-01T00:00:00.000Z');
    final restored = SyncOperation.fromDb(op.toDb());
    expect(restored.data, {'amount': 10});
    expect(restored.status, SyncOpStatus.pending);
  });
}
