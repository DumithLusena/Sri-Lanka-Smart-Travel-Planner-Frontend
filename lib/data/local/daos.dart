import 'dart:convert';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import '../models/destination.dart';
import '../models/expense.dart';
import '../models/itinerary.dart';
import '../models/json_utils.dart';
import '../models/sync_models.dart';
import '../models/trip.dart';

String _now() => DateTime.now().toUtc().toIso8601String();

class SettingsDao {
  SettingsDao(this._db);
  final DatabaseExecutor _db;

  Future<String?> get(String key) async {
    final rows = await _db.query('settings', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> set(String key, String? value) async {
    if (value == null) {
      await remove(key);
      return;
    }
    await _db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String key) => _db.delete('settings', where: 'key = ?', whereArgs: [key]);

  Future<Map<String, dynamic>?> getJson(String key) async {
    final v = await get(key);
    return v == null ? null : asMap(v);
  }

  Future<void> setJson(String key, Map<String, dynamic>? value) => set(key, value == null ? null : jsonEncode(value));
}

class DestinationDao {
  DestinationDao(this._db);
  final Database _db;

  Map<String, Object?> _row(Destination d, String cachedAt) => {
    'id': d.id,
    'name': d.name,
    'category_slug': d.category.slug,
    'is_featured': d.isFeatured ? 1 : 0,
    'popularity': d.popularityScore,
    'rating': d.rating,
    'json': jsonEncode(d.toJson()),
    'cached_at': cachedAt,
  };

  Future<void> replaceAll(List<Destination> items) async {
    final cachedAt = _now();
    await _db.transaction((txn) async {
      await txn.delete('destinations');
      final batch = txn.batch();
      for (final d in items) {
        batch.insert('destinations', _row(d, cachedAt), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsert(Destination d) =>
      _db.insert('destinations', _row(d, _now()), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Destination>> all() async {
    final rows = await _db.query('destinations', orderBy: 'popularity DESC, name ASC');
    return rows.map((r) => Destination.fromJson(asMap(r['json']))).toList();
  }

  Future<Destination?> byId(int id) async {
    final rows = await _db.query('destinations', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Destination.fromJson(asMap(rows.first['json']));
  }

  Future<int> count() async => Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM destinations')) ?? 0;

  Future<DateTime?> lastCachedAt() async {
    final rows = await _db.rawQuery('SELECT MAX(cached_at) AS t FROM destinations');
    return asDateTimeOrNull(rows.first['t']);
  }

  Future<void> replaceCategories(List<DestinationCategory> items) async {
    await _db.transaction((txn) async {
      await txn.delete('categories');
      for (var i = 0; i < items.length; i++) {
        await txn.insert('categories', {'id': items[i].id, 'sort': i, 'json': jsonEncode(items[i].toJson())});
      }
    });
  }

  Future<List<DestinationCategory>> categories() async {
    final rows = await _db.query('categories', orderBy: 'sort ASC');
    return rows.map((r) => DestinationCategory.fromJson(asMap(r['json']))).toList();
  }

  Future<void> clear() async {
    await _db.delete('destinations');
    await _db.delete('categories');
  }
}

class SavedDao {
  SavedDao(this._db);
  final Database _db;

  Future<List<int>> idsNewestFirst() async {
    final rows = await _db.query('saved_destinations', orderBy: 'saved_at DESC');
    return rows.map((r) => r['destination_id'] as int).toList();
  }

  Future<void> add(int destinationId) => _db.insert(
    'saved_destinations',
    {'destination_id': destinationId, 'saved_at': _now()},
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );

  Future<void> remove(int destinationId) =>
      _db.delete('saved_destinations', where: 'destination_id = ?', whereArgs: [destinationId]);

  Future<void> replaceAll(List<int> ids) async {
    final existing = (await idsNewestFirst()).toSet();
    await _db.transaction((txn) async {
      for (final id in existing.difference(ids.toSet())) {
        await txn.delete('saved_destinations', where: 'destination_id = ?', whereArgs: [id]);
      }
      for (final id in ids.toSet().difference(existing)) {
        await txn.insert('saved_destinations', {'destination_id': id, 'saved_at': _now()},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }
}

class TripDao {
  TripDao(this._db);
  final Database _db;

  Future<List<Trip>> all() async {
    final rows = await _db.query('trips', orderBy: 'start_date ASC, created_at ASC');
    return rows.map(Trip.fromDb).toList();
  }

  Future<Trip?> byId(String id) async {
    final rows = await _db.query('trips', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Trip.fromDb(rows.first);
  }

  Future<void> upsert(Trip trip) => _db.insert('trips', trip.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> setVersion(String id, int version) =>
      _db.update('trips', {'version': version}, where: 'id = ?', whereArgs: [id]);

  Future<void> deleteCascade(String id) async {
    await _db.transaction((txn) async {
      final its = await txn.query('itineraries', columns: ['id'], where: 'trip_id = ?', whereArgs: [id]);
      for (final it in its) {
        await txn.delete('activities', where: 'itinerary_id = ?', whereArgs: [it['id']]);
      }
      await txn.delete('itineraries', where: 'trip_id = ?', whereArgs: [id]);
      await txn.delete('expenses', where: 'trip_id = ?', whereArgs: [id]);
      await txn.delete('trips', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> count() async => Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM trips')) ?? 0;
}

class ItineraryDao {
  ItineraryDao(this._db);
  final Database _db;

  Future<Itinerary?> forTrip(String tripId) async {
    final rows = await _db.query('itineraries',
        where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'updated_at DESC', limit: 1);
    return rows.isEmpty ? null : Itinerary.fromDb(rows.first);
  }

  Future<Itinerary?> byId(String id) async {
    final rows = await _db.query('itineraries', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Itinerary.fromDb(rows.first);
  }

  Future<List<String>> idsForTrip(String tripId) async {
    final rows = await _db.query('itineraries', columns: ['id'], where: 'trip_id = ?', whereArgs: [tripId]);
    return rows.map((r) => r['id'] as String).toList();
  }

  Future<void> upsert(Itinerary it) =>
      _db.insert('itineraries', it.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> setVersion(String id, int version) =>
      _db.update('itineraries', {'version': version}, where: 'id = ?', whereArgs: [id]);

  Future<void> replaceForTrip(Itinerary itinerary, List<ItineraryActivity> activities) async {
    await _db.transaction((txn) async {
      final old = await txn.query('itineraries', columns: ['id'], where: 'trip_id = ?', whereArgs: [itinerary.tripId]);
      for (final o in old) {
        await txn.delete('activities', where: 'itinerary_id = ?', whereArgs: [o['id']]);
      }
      await txn.delete('itineraries', where: 'trip_id = ?', whereArgs: [itinerary.tripId]);
      await txn.insert('itineraries', itinerary.toDb());
      final batch = txn.batch();
      for (final a in activities) {
        batch.insert('activities', a.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> deleteCascade(String id) async {
    await _db.transaction((txn) async {
      await txn.delete('activities', where: 'itinerary_id = ?', whereArgs: [id]);
      await txn.delete('itineraries', where: 'id = ?', whereArgs: [id]);
    });
  }
}

class ActivityDao {
  ActivityDao(this._db);
  final Database _db;

  Future<List<ItineraryActivity>> forItinerary(String itineraryId) async {
    final rows = await _db.query('activities',
        where: 'itinerary_id = ?', whereArgs: [itineraryId], orderBy: 'day_number ASC, position ASC, start_time ASC');
    return rows.map(ItineraryActivity.fromDb).toList();
  }

  Future<ItineraryActivity?> byId(String id) async {
    final rows = await _db.query('activities', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : ItineraryActivity.fromDb(rows.first);
  }

  Future<void> upsert(ItineraryActivity a) =>
      _db.insert('activities', a.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> upsertAll(List<ItineraryActivity> items) async {
    final batch = _db.batch();
    for (final a in items) {
      batch.insert('activities', a.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> setVersion(String id, int version) =>
      _db.update('activities', {'version': version}, where: 'id = ?', whereArgs: [id]);

  Future<void> delete(String id) => _db.delete('activities', where: 'id = ?', whereArgs: [id]);

  Future<int> nextPosition(String itineraryId, int dayNumber) async {
    final rows = await _db.rawQuery(
      'SELECT COALESCE(MAX(position) + 1, 0) AS next FROM activities WHERE itinerary_id = ? AND day_number = ?',
      [itineraryId, dayNumber],
    );
    return asInt(rows.first['next']);
  }
}

class ExpenseDao {
  ExpenseDao(this._db);
  final Database _db;

  Future<List<Expense>> forTrip(String tripId) async {
    final rows = await _db.query('expenses',
        where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'expense_date DESC, rowid DESC');
    return rows.map(Expense.fromDb).toList();
  }

  Future<Map<String, double>> totalsByTrip() async {
    final rows = await _db.rawQuery('SELECT trip_id, SUM(amount) AS total FROM expenses GROUP BY trip_id');
    return {for (final r in rows) r['trip_id'] as String: asDouble(r['total'])};
  }

  Future<Expense?> byId(String id) async {
    final rows = await _db.query('expenses', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Expense.fromDb(rows.first);
  }

  Future<void> upsert(Expense e) => _db.insert('expenses', e.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> setVersion(String id, int version) =>
      _db.update('expenses', {'version': version}, where: 'id = ?', whereArgs: [id]);

  Future<void> delete(String id) => _db.delete('expenses', where: 'id = ?', whereArgs: [id]);
}

class SyncQueueDao {
  SyncQueueDao(this._db);
  final Database _db;

  Future<List<SyncOperation>> all() async {
    final rows = await _db.query('sync_queue', orderBy: 'id ASC');
    return rows.map(SyncOperation.fromDb).toList();
  }

  Future<int> count() async => Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM sync_queue')) ?? 0;

  Future<int> failedCount() async =>
      Sqflite.firstIntValue(await _db.rawQuery("SELECT COUNT(*) FROM sync_queue WHERE status = 'failed'")) ?? 0;

  Future<SyncOperation?> pendingFor(String entity, String entityId) async {
    final rows = await _db.query('sync_queue',
        where: "entity = ? AND entity_id = ? AND status != 'inFlight'",
        whereArgs: [entity, entityId],
        orderBy: 'id DESC',
        limit: 1);
    return rows.isEmpty ? null : SyncOperation.fromDb(rows.first);
  }

  Future<bool> hasAnyFor(String entity, String entityId) async {
    final rows = await _db.query('sync_queue',
        columns: ['id'], where: 'entity = ? AND entity_id = ?', whereArgs: [entity, entityId], limit: 1);
    return rows.isNotEmpty;
  }

  Future<Set<String>> entityIdsWithPendingOps(String entity) async {
    final rows = await _db.query('sync_queue', columns: ['entity_id'], where: 'entity = ?', whereArgs: [entity]);
    return rows.map((r) => r['entity_id'] as String).toSet();
  }

  Future<int> insert(SyncOperation op) => _db.insert('sync_queue', op.toDb()..remove('id'));

  Future<void> replace(SyncOperation op) =>
      _db.update('sync_queue', op.toDb()..remove('id'), where: 'id = ?', whereArgs: [op.localId]);

  Future<void> deleteById(int localId) => _db.delete('sync_queue', where: 'id = ?', whereArgs: [localId]);

  Future<void> deleteByOpId(String opId) => _db.delete('sync_queue', where: 'op_id = ?', whereArgs: [opId]);

  Future<List<SyncOperation>> ready({required DateTime now, required int maxAttempts, int limit = 100}) async {
    final rows = await _db.query('sync_queue',
        where: "status = 'pending' AND attempts < ? AND (next_attempt_at IS NULL OR next_attempt_at <= ?)",
        whereArgs: [maxAttempts, now.toUtc().toIso8601String()],
        orderBy: 'id ASC',
        limit: limit);
    return rows.map(SyncOperation.fromDb).toList();
  }

  Future<void> markInFlight(List<int> ids) async {
    if (ids.isEmpty) return;
    await _db.rawUpdate(
      "UPDATE sync_queue SET status = 'inFlight' WHERE id IN (${List.filled(ids.length, '?').join(',')})",
      ids,
    );
  }

  Future<void> markRetry(List<int> ids, {required String error, required int maxAttempts}) async {
    for (final id in ids) {
      final rows = await _db.query('sync_queue', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) continue;
      final attempts = asInt(rows.first['attempts']) + 1;
      final int shift = attempts - 1 > 10 ? 10 : attempts - 1;
      final int raw = 5 * (1 << shift); // 5s, 10s, 20s, 40s ...
      final int delaySeconds = raw > 600 ? 600 : raw;
      await _db.update(
        'sync_queue',
        {
          'attempts': attempts,
          'last_error': error,
          'status': attempts >= maxAttempts ? 'failed' : 'pending',
          'next_attempt_at': DateTime.now().add(Duration(seconds: delaySeconds)).toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  Future<void> resetForRetry() => _db.rawUpdate(
      "UPDATE sync_queue SET status = 'pending', attempts = 0, next_attempt_at = NULL WHERE status != 'inFlight'");

  Future<void> resetInFlight() => _db.rawUpdate("UPDATE sync_queue SET status = 'pending' WHERE status = 'inFlight'");

  Future<void> rebaseVersion(String entity, String entityId, int version) => _db.rawUpdate(
    "UPDATE sync_queue SET base_version = ? WHERE entity = ? AND entity_id = ? AND action != 'create' AND status != 'inFlight'",
    [version, entity, entityId],
  );

  Future<void> removePendingChildren(List<String> parentIds) async {
    if (parentIds.isEmpty) return;
    await _db.delete(
      'sync_queue',
      where: "parent_id IN (${List.filled(parentIds.length, '?').join(',')}) AND status != 'inFlight'",
      whereArgs: parentIds,
    );
  }

  Future<void> clear() => _db.delete('sync_queue');
}

class ConflictDao {
  ConflictDao(this._db);
  final Database _db;

  Future<List<SyncConflict>> all() async {
    final rows = await _db.query('sync_conflicts', orderBy: 'id DESC');
    return rows.map(SyncConflict.fromDb).toList();
  }

  Future<int> insert(SyncConflict c) => _db.insert('sync_conflicts', c.toDb()..remove('id'));
  Future<void> delete(int id) => _db.delete('sync_conflicts', where: 'id = ?', whereArgs: [id]);
  Future<void> clear() => _db.delete('sync_conflicts');
  Future<int> count() async => Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM sync_conflicts')) ?? 0;
}

class ImageCacheDao {
  ImageCacheDao(this._db);
  final Database _db;

  Future<Uint8List?> get(String url) async {
    final rows = await _db.query('image_cache', columns: ['bytes'], where: 'url = ?', whereArgs: [url], limit: 1);
    return rows.isEmpty ? null : rows.first['bytes'] as Uint8List;
  }

  Future<void> put(String url, Uint8List bytes) => _db.insert(
    'image_cache',
    {'url': url, 'bytes': bytes, 'fetched_at': _now()},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<int> sizeBytes() async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COALESCE(SUM(LENGTH(bytes)), 0) FROM image_cache')) ?? 0;

  Future<void> clear() => _db.delete('image_cache');
}
