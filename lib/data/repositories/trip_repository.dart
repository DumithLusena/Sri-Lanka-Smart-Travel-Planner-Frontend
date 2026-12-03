import '../models/expense.dart';
import '../models/itinerary.dart';
import '../models/sync_models.dart';
import '../models/trip.dart';
import '../remote/remote_apis.dart';
import 'offline_first.dart';

class TripRepository extends OfflineFirstRepository {
  TripRepository({required this.api, required super.local, required super.sync, required super.connectivity});

  final TripApi api;

  Future<List<Trip>> trips() => local.trips.all();
  Future<Trip?> trip(String id) => local.trips.byId(id);
  Future<Map<String, double>> spentByTrip() => local.expenses.totalsByTrip();

  Future<Trip> createTrip(Trip trip) async {
    await local.trips.upsert(trip);
    final server = await sendOrQueue<Trip>(
      op: operation(entity: SyncEntity.trip, action: SyncAction.create, entityId: trip.id, data: trip.toApiJson()),
      remote: () => api.create(trip),
      revert: () => local.trips.deleteCascade(trip.id),
    );
    if (server != null) await local.trips.upsert(server);
    return server ?? trip;
  }

  Future<Trip> updateTrip(Trip updated) async {
    final previous = await local.trips.byId(updated.id);
    final baseVersion = previous?.version ?? updated.version;
    final optimistic = updated.copyWith(updatedAt: DateTime.now());
    await local.trips.upsert(optimistic);
    final server = await sendOrQueue<Trip>(
      op: operation(
        entity: SyncEntity.trip,
        action: SyncAction.update,
        entityId: updated.id,
        baseVersion: baseVersion,
        data: updated.toApiJson(),
      ),
      remote: () => api.update(updated, baseVersion: baseVersion),
      revert: previous == null ? null : () => local.trips.upsert(previous),
    );
    if (server != null) await local.trips.upsert(server);
    return server ?? optimistic;
  }

  Future<void> deleteTrip(Trip trip) async {
    final current = await local.trips.byId(trip.id) ?? trip;
    final itineraryIds = await local.itineraries.idsForTrip(trip.id);
    await local.trips.deleteCascade(trip.id);
    if (current.version == 0) {
      await local.queue.removePendingChildren([trip.id, ...itineraryIds]);
    }
    await sendOrQueue<void>(
      op: operation(entity: SyncEntity.trip, action: SyncAction.delete, entityId: trip.id, baseVersion: current.version),
      remote: () => api.delete(trip.id, baseVersion: current.version),
    );
  }

  Future<Itinerary?> itineraryForTrip(String tripId) => local.itineraries.forTrip(tripId);

  Future<List<ItineraryActivity>> activities(String itineraryId) => local.activities.forItinerary(itineraryId);

  Future<Itinerary> saveItinerary(Itinerary itinerary, List<ItineraryActivity> items) async {
    await local.itineraries.replaceForTrip(itinerary, items);
    final server = await sendOrQueue<Itinerary>(
      op: operation(
        entity: SyncEntity.itinerary,
        action: SyncAction.create,
        entityId: itinerary.id,
        parentId: itinerary.tripId,
        data: {
          'title': itinerary.title,
          'summary': itinerary.summary,
          'source': itinerary.source.name,
          'aiModel': itinerary.aiModel,
          'disclaimer': itinerary.disclaimer,
          'activities': [for (final a in items) {'id': a.id, ...a.toApiJson()}],
        },
      ),
      remote: () => api.saveItinerary(itinerary, items),
      revert: () => local.itineraries.deleteCascade(itinerary.id),
    );
    if (server != null) {
      await local.itineraries.upsert(server);
      for (final a in items) {
        await local.activities.setVersion(a.id, 1);
      }
    }
    return server ?? itinerary;
  }

  Future<Itinerary> renameItinerary(Itinerary it, String title, String? summary) async {
    final updated = it.copyWith(title: title, summary: summary);
    await local.itineraries.upsert(updated);
    final server = await sendOrQueue<Itinerary>(
      op: operation(
        entity: SyncEntity.itinerary,
        action: SyncAction.update,
        entityId: it.id,
        parentId: it.tripId,
        baseVersion: it.version,
        data: {'title': title, 'summary': summary},
      ),
      remote: () => api.updateItinerary(updated, baseVersion: it.version),
      revert: () => local.itineraries.upsert(it),
    );
    if (server != null) await local.itineraries.upsert(server);
    return server ?? updated;
  }

  Future<void> deleteItinerary(Itinerary it) async {
    await local.itineraries.deleteCascade(it.id);
    if (it.version == 0) await local.queue.removePendingChildren([it.id]);
    await sendOrQueue<void>(
      op: operation(entity: SyncEntity.itinerary, action: SyncAction.delete, entityId: it.id, baseVersion: it.version),
      remote: () => api.deleteItinerary(it.id),
    );
  }

  Future<int> nextPosition(String itineraryId, int dayNumber) => local.activities.nextPosition(itineraryId, dayNumber);

  Future<ItineraryActivity> addActivity(ItineraryActivity a) async {
    await local.activities.upsert(a);
    final server = await sendOrQueue<ItineraryActivity>(
      op: operation(
        entity: SyncEntity.activity,
        action: SyncAction.create,
        entityId: a.id,
        parentId: a.itineraryId,
        data: a.toApiJson(),
      ),
      remote: () => api.addActivity(a),
      revert: () => local.activities.delete(a.id),
    );
    if (server != null) await local.activities.upsert(server);
    return server ?? a;
  }

  Future<ItineraryActivity> updateActivity(ItineraryActivity a) async {
    final previous = await local.activities.byId(a.id);
    final baseVersion = previous?.version ?? a.version;
    await local.activities.upsert(a);
    final server = await sendOrQueue<ItineraryActivity>(
      op: operation(
        entity: SyncEntity.activity,
        action: SyncAction.update,
        entityId: a.id,
        parentId: a.itineraryId,
        baseVersion: baseVersion,
        data: a.toApiJson(),
      ),
      remote: () => api.updateActivity(a, baseVersion: baseVersion),
      revert: previous == null ? null : () => local.activities.upsert(previous),
    );
    if (server != null) await local.activities.upsert(server);
    return server ?? a;
  }

  Future<void> deleteActivity(ItineraryActivity a) async {
    final current = await local.activities.byId(a.id) ?? a;
    await local.activities.delete(a.id);
    await sendOrQueue<void>(
      op: operation(
        entity: SyncEntity.activity,
        action: SyncAction.delete,
        entityId: a.id,
        parentId: a.itineraryId,
        baseVersion: current.version,
      ),
      remote: () => api.deleteActivity(a.id, baseVersion: current.version),
    );
  }

  Future<void> reorderActivities(String itineraryId, List<ItineraryActivity> reordered) async {
    final previous = <ItineraryActivity>[];
    final changed = <ItineraryActivity>[];
    for (final a in reordered) {
      final old = await local.activities.byId(a.id);
      if (old != null && (old.dayNumber != a.dayNumber || old.position != a.position)) {
        previous.add(old);
        changed.add(a);
      }
    }
    if (changed.isEmpty) return;
    await local.activities.upsertAll(changed);

    final canSendNow = connectivity.isOnline && await local.queue.count() == 0 && changed.every((a) => a.version > 0);
    if (canSendNow) {
      try {
        final server = await api.reorder(itineraryId, changed);
        await local.activities.upsertAll(server);
        return;
      } catch (_) {
        for (final a in previous) {
          await local.activities.upsert(a);
        }
      }
    }
    for (final a in changed) {
      await sync.enqueue(operation(
        entity: SyncEntity.activity,
        action: a.version == 0 ? SyncAction.create : SyncAction.update,
        entityId: a.id,
        parentId: a.itineraryId,
        baseVersion: a.version,
        data: a.version == 0 ? a.toApiJson() : {'dayNumber': a.dayNumber, 'position': a.position},
      ));
    }
  }

  Future<List<Expense>> expenses(String tripId) => local.expenses.forTrip(tripId);

  Future<Expense> addExpense(Expense e) async {
    await local.expenses.upsert(e);
    final server = await sendOrQueue<Expense>(
      op: operation(entity: SyncEntity.expense, action: SyncAction.create, entityId: e.id, parentId: e.tripId, data: e.toApiJson()),
      remote: () => api.addExpense(e),
      revert: () => local.expenses.delete(e.id),
    );
    if (server != null) await local.expenses.upsert(server);
    return server ?? e;
  }

  Future<Expense> updateExpense(Expense e) async {
    final previous = await local.expenses.byId(e.id);
    final baseVersion = previous?.version ?? e.version;
    await local.expenses.upsert(e);
    final server = await sendOrQueue<Expense>(
      op: operation(
        entity: SyncEntity.expense,
        action: SyncAction.update,
        entityId: e.id,
        parentId: e.tripId,
        baseVersion: baseVersion,
        data: e.toApiJson(),
      ),
      remote: () => api.updateExpense(e, baseVersion: baseVersion),
      revert: previous == null ? null : () => local.expenses.upsert(previous),
    );
    if (server != null) await local.expenses.upsert(server);
    return server ?? e;
  }

  Future<void> deleteExpense(Expense e) async {
    final current = await local.expenses.byId(e.id) ?? e;
    await local.expenses.delete(e.id);
    await sendOrQueue<void>(
      op: operation(
        entity: SyncEntity.expense,
        action: SyncAction.delete,
        entityId: e.id,
        parentId: e.tripId,
        baseVersion: current.version,
      ),
      remote: () => api.deleteExpense(e.id, baseVersion: current.version),
    );
  }
}
