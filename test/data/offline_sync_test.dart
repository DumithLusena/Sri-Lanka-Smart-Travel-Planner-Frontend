import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/core/utils/uuid.dart';
import 'package:sri_lanka_travel_planner/data/models/expense.dart';
import 'package:sri_lanka_travel_planner/data/models/itinerary.dart';
import 'package:sri_lanka_travel_planner/data/models/sync_models.dart';
import 'package:sri_lanka_travel_planner/data/models/trip.dart';
import 'package:sri_lanka_travel_planner/data/repositories/offline_first.dart';

import '../helpers/harness.dart';

Trip sampleTrip({String title = 'Cultural triangle'}) => Trip(
      id: Uuid.v4(),
      title: title,
      startDate: DateTime(2027, 2, 1),
      endDate: DateTime(2027, 2, 4),
      travellers: 2,
      budget: 120000,
      destinationIds: const [1, 6],
    );

void main() {
  late Harness h;

  tearDown(() async => h.dispose());

  group('online (direct REST path)', () {
    setUp(() async => h = await Harness.create());

    test('creating a trip calls POST /trips and stores the server version', () async {
      final trip = await h.trips.createTrip(sampleTrip());
      expect(h.server.countRequests('POST', '/api/trips'), 1);
      expect(trip.version, 1);
      expect((await h.local.trips.byId(trip.id))!.version, 1);
      expect(await h.local.queue.count(), 0);
    });

    test('a version conflict loads the server copy and records a conflict', () async {
      final trip = await h.trips.createTrip(sampleTrip());
      h.server.editOnServer('trip', trip.id, {'title': 'Edited elsewhere'});
      await expectLater(h.trips.updateTrip(trip.copyWith(title: 'Mine')), throwsA(isA<ConflictException>()));
      expect((await h.local.trips.byId(trip.id))!.title, 'Edited elsewhere');
      final conflicts = await h.local.conflicts.all();
      expect(conflicts.single.reason, 'version_mismatch');
      expect(conflicts.single.canKeepMine, isTrue);
    });

    test('a network failure during a request falls back to the queue', () async {
      h.server.online = false;
      final trip = await h.trips.createTrip(sampleTrip());
      expect(await h.local.trips.byId(trip.id), isNotNull);
      final queue = await h.local.queue.all();
      expect(queue.single.action, SyncAction.create);
      expect(h.connectivity.isOnline, isFalse, reason: 'failed request marks the app offline');
    });
  });

  group('offline queue and synchronisation', () {
    setUp(() async => h = await Harness.create(online: false));

    test('changes made offline are stored locally and queued', () async {
      expect(h.connectivity.isOnline, isFalse);
      final trip = await h.trips.createTrip(sampleTrip());
      await h.trips.addExpense(Expense(
        id: Uuid.v4(), tripId: trip.id, category: ExpenseCategory.food, title: 'Kottu', amount: 1500, expenseDate: DateTime(2027, 2, 1),
      ));
      expect(await h.local.trips.all(), hasLength(1));
      expect(await h.local.expenses.forTrip(trip.id), hasLength(1));
      expect(await h.local.queue.count(), 2);
      expect(h.server.requests.where((r) => !r.url.path.endsWith('/health')), isEmpty);
    });

    test('duplicate prevention: create + edits collapse into one create', () async {
      final trip = await h.trips.createTrip(sampleTrip());
      await h.trips.updateTrip(trip.copyWith(title: 'Renamed once'));
      await h.trips.updateTrip(trip.copyWith(title: 'Renamed twice', budget: 99000));
      final queue = await h.local.queue.all();
      expect(queue, hasLength(1));
      expect(queue.single.action, SyncAction.create);
      expect(queue.single.data!['title'], 'Renamed twice');
      expect(queue.single.data!['budget'], 99000);
    });

    test('create then delete offline never reaches the server (children dropped too)', () async {
      final trip = await h.trips.createTrip(sampleTrip());
      await h.trips.addExpense(Expense(
        id: Uuid.v4(), tripId: trip.id, category: ExpenseCategory.transport, title: 'Bus', amount: 300, expenseDate: DateTime(2027, 2, 1),
      ));
      await h.trips.deleteTrip(trip);
      expect(await h.local.queue.count(), 0);
      expect(await h.local.trips.all(), isEmpty);
    });

    test('automatic sync when connectivity returns pushes the queue in order', () async {
      final trip = await h.trips.createTrip(sampleTrip());
      final it = Itinerary(id: Uuid.v4(), tripId: trip.id, title: 'Plan');
      final act = ItineraryActivity(id: Uuid.v4(), itineraryId: it.id, dayNumber: 1, position: 0, title: 'Sigiriya climb');
      await h.trips.saveItinerary(it, [act]);
      await h.trips.addActivity(ItineraryActivity(id: Uuid.v4(), itineraryId: it.id, dayNumber: 2, position: 0, title: 'Dambulla caves'));
      await h.trips.addExpense(Expense(
        id: Uuid.v4(), tripId: trip.id, category: ExpenseCategory.accommodation, title: 'Hotel', amount: 18000, expenseDate: DateTime(2027, 2, 1),
      ));
      expect(await h.local.queue.count(), 4);

      await h.goOnline();
      await h.sync.syncNow();

      expect(await h.local.queue.count(), 0);
      expect(h.server.trips[trip.id]!['title'], 'Cultural triangle');
      expect(h.server.itineraries, hasLength(1));
      expect(h.server.activities, hasLength(2));
      expect(h.server.expenses, hasLength(1));
      expect((await h.local.trips.byId(trip.id))!.version, 1);
      expect((await h.local.activities.byId(act.id))!.version, 1);
      expect(h.sync.lastSyncAt, isNotNull);
    });

    test('server-wins conflict resolution with "keep mine" re-apply', () async {
      await h.goOnline();
      final trip = await h.trips.createTrip(sampleTrip());
      await h.goOffline();
      h.server.editOnServer('trip', trip.id, {'title': 'Edited on laptop'});
      await h.trips.updateTrip(trip.copyWith(title: 'Edited on phone (offline)'));

      await h.goOnline();
      await h.sync.syncNow();
      expect((await h.local.trips.byId(trip.id))!.title, 'Edited on laptop', reason: 'server copy applied');
      final conflict = (await h.sync.conflicts()).single;
      expect(conflict.reason, 'version_mismatch');

      await h.sync.keepMine(conflict);
      await h.sync.syncNow();
      expect(h.server.trips[trip.id]!['title'], 'Edited on phone (offline)');
      expect(h.server.trips[trip.id]!['version'], 3);
      expect(await h.sync.conflicts(), isEmpty);
    });

    test('pull applies deletions made on another device', () async {
      await h.goOnline();
      final trip = await h.trips.createTrip(sampleTrip());
      h.server.deleteOnServer('trip', trip.id);
      await h.sync.syncNow();
      expect(await h.local.trips.byId(trip.id), isNull);
    });

    test('failed pushes are retried with backoff and keep the change', () async {
      await h.trips.createTrip(sampleTrip());
      h.server.failPushWith500 = true;
      await h.goOnline();
      await h.sync.syncNow();
      final op = (await h.local.queue.all()).single;
      expect(op.attempts, 1);
      expect(op.status, SyncOpStatus.pending);
      expect(op.nextAttemptAt!.isAfter(DateTime.now()), isTrue);
      expect(op.lastError, 'boom');

      h.server.failPushWith500 = false;
      await h.sync.retryFailed();
      expect(await h.local.queue.count(), 0);
    });

    test('saved destinations work offline and sync later', () async {
      await h.destinations.setSaved(4, true);
      await h.destinations.setSaved(6, true);
      await h.destinations.setSaved(6, false);
      expect(await h.destinations.savedIds(), [4]);
      final queue = await h.local.queue.all();
      expect(queue.map((o) => o.entityId), ['4']);
    });
  });
}
