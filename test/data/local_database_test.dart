import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sri_lanka_travel_planner/data/local/local_database.dart';
import 'package:sri_lanka_travel_planner/data/models/expense.dart';
import 'package:sri_lanka_travel_planner/data/models/itinerary.dart';
import 'package:sri_lanka_travel_planner/data/models/sync_models.dart';
import 'package:sri_lanka_travel_planner/data/models/trip.dart';

void main() {
  late LocalDatabase db;

  setUpAll(sqfliteFfiInit);
  setUp(() async => db = await LocalDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath));
  tearDown(() async => db.close());

  final trip = Trip(id: 't1', title: 'Coast', startDate: DateTime(2027, 3, 1), endDate: DateTime(2027, 3, 3), destinationIds: const [3, 4]);

  SyncOperation op(String id, {SyncAction action = SyncAction.update, int? base}) => SyncOperation(
    opId: 'op-$id-${action.name}',
    entity: SyncEntity.trip,
    action: action,
    entityId: id,
    baseVersion: base,
    data: const {'title': 'x'},
    createdAt: DateTime.now(),
  );

  test('stores and reads trips; cascade delete removes children', () async {
    await db.trips.upsert(trip);
    await db.itineraries.replaceForTrip(
      const Itinerary(id: 'i1', tripId: 't1', title: 'Plan'),
      const [ItineraryActivity(id: 'a1', itineraryId: 'i1', dayNumber: 1, position: 0, title: 'Fort walk')],
    );
    await db.expenses.upsert(Expense(id: 'e1', tripId: 't1', category: ExpenseCategory.food, title: 'Lunch', amount: 1200, expenseDate: DateTime(2027, 3, 1)));

    expect((await db.trips.all()).single.destinationIds, [3, 4]);
    expect((await db.itineraries.forTrip('t1'))!.title, 'Plan');
    expect(await db.expenses.totalsByTrip(), {'t1': 1200.0});

    await db.trips.deleteCascade('t1');
    expect(await db.trips.all(), isEmpty);
    expect(await db.itineraries.forTrip('t1'), isNull);
    expect(await db.activities.forItinerary('i1'), isEmpty);
    expect(await db.expenses.forTrip('t1'), isEmpty);
  });

  test('replacing an itinerary keeps a single itinerary per trip', () async {
    await db.itineraries.replaceForTrip(const Itinerary(id: 'old', tripId: 't1', title: 'Old'),
        const [ItineraryActivity(id: 'x', itineraryId: 'old', dayNumber: 1, position: 0, title: 'x')]);
    await db.itineraries.replaceForTrip(const Itinerary(id: 'new', tripId: 't1', title: 'New'), const []);
    expect((await db.itineraries.idsForTrip('t1')), ['new']);
    expect(await db.activities.byId('x'), isNull);
    expect(await db.activities.nextPosition('new', 1), 0);
  });

  test('sync queue: ordering, in-flight exclusion, rebasing and backoff', () async {
    await db.queue.insert(op('t1', base: 1));
    await db.queue.insert(op('t2', base: 1));
    final ready = await db.queue.ready(now: DateTime.now(), maxAttempts: 3);
    expect(ready.map((o) => o.entityId), ['t1', 't2']);

    await db.queue.markInFlight([ready.first.localId!]);
    expect(await db.queue.pendingFor(SyncEntity.trip, 't1'), isNull, reason: 'in-flight ops are not merged into');
    expect(await db.queue.hasAnyFor(SyncEntity.trip, 't1'), isTrue);
    await db.queue.resetInFlight();
    expect((await db.queue.pendingFor(SyncEntity.trip, 't1'))!.status, SyncOpStatus.pending);

    await db.queue.rebaseVersion(SyncEntity.trip, 't2', 7);
    expect((await db.queue.pendingFor(SyncEntity.trip, 't2'))!.baseVersion, 7);

    final id = ready.last.localId!;
    for (var i = 0; i < 3; i++) {
      await db.queue.markRetry([id], error: 'HTTP 500', maxAttempts: 3);
    }
    final failed = (await db.queue.all()).firstWhere((o) => o.localId == id);
    expect(failed.status, SyncOpStatus.failed);
    expect(failed.attempts, 3);
    expect(await db.queue.failedCount(), 1);
    expect(await db.queue.ready(now: DateTime.now().add(const Duration(hours: 1)), maxAttempts: 3), hasLength(1));

    await db.queue.resetForRetry();
    expect(await db.queue.failedCount(), 0);
  });

  test('removes queued children of a parent that never synced', () async {
    await db.queue.insert(SyncOperation(
      opId: 'child', entity: SyncEntity.expense, action: SyncAction.create, entityId: 'e9', parentId: 't9', createdAt: DateTime.now(),
    ));
    await db.queue.removePendingChildren(['t9']);
    expect(await db.queue.count(), 0);
  });

  test('settings, saved destinations and image cache', () async {
    await db.settings.set('theme_mode', 'dark');
    expect(await db.settings.get('theme_mode'), 'dark');
    await db.settings.setJson('user', {'id': 1});
    expect(await db.settings.getJson('user'), {'id': 1});

    await db.saved.add(4);
    await db.saved.add(4);
    await db.saved.replaceAll([4, 6]);
    expect((await db.saved.idsNewestFirst()).toSet(), {4, 6});

    await db.images.put('https://img/1.jpg', Uint8List.fromList([1, 2, 3]));
    expect(await db.images.get('https://img/1.jpg'), [1, 2, 3]);
    expect(await db.images.sizeBytes(), 3);

    await db.clearUserData();
    expect(await db.saved.idsNewestFirst(), isEmpty);
    expect(await db.settings.get('theme_mode'), 'dark', reason: 'app settings survive logout');
  });
}
