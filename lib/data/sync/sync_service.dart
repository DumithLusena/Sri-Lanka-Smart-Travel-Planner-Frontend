import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/utils/uuid.dart';
import '../local/local_database.dart';
import '../models/expense.dart';
import '../models/itinerary.dart';
import '../models/json_utils.dart';
import '../models/sync_models.dart';
import '../models/trip.dart';
import '../remote/remote_apis.dart';
import 'sync_queue_coalescer.dart';

enum SyncPhase { idle, syncing, error }

class SyncService extends ChangeNotifier {
  SyncService({
    required this.local,
    required this.api,
    required this.connectivity,
    SyncQueueCoalescer coalescer = const SyncQueueCoalescer(),
  }) : _coalescer = coalescer {
    _connectivitySub = connectivity.changes.listen((online) {
      if (online) unawaited(syncNow());
    });
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (connectivity.isOnline && _pendingCount > 0) unawaited(syncNow());
    });
  }

  static const _lastPullKey = 'sync_last_pull_at';
  static const _lastSyncKey = 'sync_last_success_at';

  final LocalDatabase local;
  final SyncApi api;
  final ConnectivityService connectivity;
  final SyncQueueCoalescer _coalescer;
  StreamSubscription<bool>? _connectivitySub;
  Timer? _timer;
  Timer? _debounce;

  SyncPhase _phase = SyncPhase.idle;
  String? _lastError;
  DateTime? _lastSyncAt;
  int _pendingCount = 0;
  int _failedCount = 0;
  int _conflictCount = 0;
  Completer<void>? _running;
  bool _enabled = false;
  bool _closed = false;
  int dataRevision = 0;

  Future<void>? _followUp;
  bool _followUpFull = false;

  SyncPhase get phase => _phase;
  bool get isSyncing => _phase == SyncPhase.syncing;
  String? get lastError => _lastError;
  DateTime? get lastSyncAt => _lastSyncAt;
  int get pendingCount => _pendingCount;
  int get failedCount => _failedCount;
  int get conflictCount => _conflictCount;

  Future<void> enable() async {
    if (_closed) return;
    _enabled = true;
    _lastSyncAt = asDateTimeOrNull(await local.settings.get(_lastSyncKey));
    await refreshCounts();
    unawaited(syncNow());
  }

  Future<void> disable() async {
    _enabled = false;
    _debounce?.cancel();
    await waitForIdle();
    _lastSyncAt = null;
    _lastError = null;
    await local.settings.remove(_lastPullKey);
    await local.settings.remove(_lastSyncKey);
    await refreshCounts();
  }

  Future<void> refreshCounts() async {
    _pendingCount = await local.queue.count();
    _failedCount = await local.queue.failedCount();
    _conflictCount = await local.conflicts.count();
    if (!_closed) notifyListeners();
  }

  Future<void> waitForIdle() async {
    while (_running != null || _followUp != null) {
      await (_followUp ?? _running!.future);
    }
  }

  Future<void> enqueue(SyncOperation op) async {
    final pending = await local.queue.pendingFor(op.entity, op.entityId);
    final decision = _coalescer.decide(pending, op);
    switch (decision.kind) {
      case CoalesceKind.insert:
        await local.queue.insert(decision.operation!);
      case CoalesceKind.replace:
        await local.queue.replace(decision.operation!.copyWith(opId: Uuid.v4()));
      case CoalesceKind.removeBoth:
        await local.queue.deleteById(pending!.localId!);
        if (pending.action == SyncAction.create) {
          await local.queue.removePendingChildren([op.entityId]);
        }
      case CoalesceKind.dropIncoming:
        break;
    }
    await refreshCounts();
    scheduleSync();
  }

  void scheduleSync({Duration delay = const Duration(milliseconds: 800)}) {
    if (_closed) return;
    _debounce?.cancel();
    _debounce = Timer(delay, () => unawaited(syncNow()));
  }

  Future<void> syncNow({bool fullPull = false}) {
    if (!_enabled || _closed) return Future.value();
    final running = _running;
    if (running != null) {
      _followUpFull = _followUpFull || fullPull;
      return _followUp ??= running.future.then((_) {
        final full = _followUpFull;
        _followUp = null;
        _followUpFull = false;
        return syncNow(fullPull: full);
      });
    }
    return _runSync(fullPull);
  }

  Future<void> _runSync(bool fullPull) async {
    final completer = Completer<void>();
    _running = completer;
    try {
      if (!connectivity.isOnline && !await connectivity.probe()) return;
      if (!_enabled || _closed) return;
      _phase = SyncPhase.syncing;
      _lastError = null;
      notifyListeners();
      try {
        final needFullPull = await _pushAll() || fullPull;
        await _pull(full: needFullPull);
        _lastSyncAt = DateTime.now();
        await local.settings.set(_lastSyncKey, _lastSyncAt!.toUtc().toIso8601String());
        _phase = SyncPhase.idle;
      } on ApiException catch (e) {
        _lastError = e.message;
        _phase = SyncPhase.error;
      } catch (e) {
        _lastError = 'Sync failed: $e';
        _phase = SyncPhase.error;
      }
    } finally {
      try {
        await refreshCounts();
      } catch (_) {
        // DB may be closing
      }
      _running = null;
      completer.complete();
    }
  }

  Future<bool> _pushAll() async {
    var needFullPull = false;
    for (var round = 0; round < 20; round++) {
      final batch = await local.queue.ready(now: DateTime.now(), maxAttempts: AppConfig.maxSyncAttempts);
      if (batch.isEmpty) break;
      final ids = batch.map((o) => o.localId!).toList();
      await local.queue.markInFlight(ids);
      List<SyncResult> results;
      try {
        results = await api.push(batch);
      } on ApiException catch (e) {
        await local.queue.markRetry(ids, error: e.message, maxAttempts: AppConfig.maxSyncAttempts);
        rethrow;
      } catch (e) {
        await local.queue.markRetry(ids, error: e.toString(), maxAttempts: AppConfig.maxSyncAttempts);
        rethrow;
      }
      final byOpId = {for (final r in results) r.opId: r};
      for (final op in batch) {
        final result = byOpId[op.opId];
        if (result == null) {
          await local.queue.markRetry([op.localId!], error: 'No result returned', maxAttempts: AppConfig.maxSyncAttempts);
          continue;
        }
        needFullPull = await _applyResult(op, result) || needFullPull;
      }
      dataRevision++;
    }
    return needFullPull;
  }

  Future<bool> _applyResult(SyncOperation op, SyncResult result) async {
    await local.queue.deleteById(op.localId!);
    switch (result.effectiveStatus) {
      case 'applied':
        final record = result.record;
        if (record != null && op.action != SyncAction.delete) {
          final version = asInt(record['version']);
          final stillPending = await local.queue.hasAnyFor(op.entity, op.entityId);
          if (stillPending) {
            await _setLocalVersion(op.entity, op.entityId, version);
            await local.queue.rebaseVersion(op.entity, op.entityId, version);
          } else {
            await applyServerRecord(op.entity, record);
          }
        }
        return false;
      case 'conflict':
        final server = result.serverRecord;
        await local.conflicts.insert(SyncConflict(
          entity: op.entity,
          entityId: op.entityId,
          parentId: op.parentId,
          reason: result.reason ?? 'version_mismatch',
          title: (op.data?['title'] ?? server?['title'])?.toString(),
          localData: op.data,
          serverData: server,
          createdAt: DateTime.now(),
        ));
        if (server != null) await applyServerRecord(op.entity, server);
        return false;
      default:
        await local.conflicts.insert(SyncConflict(
          entity: op.entity,
          entityId: op.entityId,
          parentId: op.parentId,
          reason: 'rejected_${result.reason ?? 'unknown'}',
          title: (op.data?['title'] ?? result.message)?.toString(),
          localData: op.data,
          createdAt: DateTime.now(),
        ));
        return true;
    }
  }

  Future<void> _setLocalVersion(String entity, String id, int version) async {
    switch (entity) {
      case SyncEntity.trip:
        await local.trips.setVersion(id, version);
      case SyncEntity.itinerary:
        await local.itineraries.setVersion(id, version);
      case SyncEntity.activity:
        await local.activities.setVersion(id, version);
      case SyncEntity.expense:
        await local.expenses.setVersion(id, version);
    }
  }

  Future<void> applyServerRecord(String entity, Map<String, dynamic> json) async {
    final deleted = json['deletedAt'] != null;
    final id = json['id']?.toString();
    switch (entity) {
      case SyncEntity.trip:
        if (deleted) {
          await local.trips.deleteCascade(id!);
        } else {
          await local.trips.upsert(Trip.fromJson(json));
        }
      case SyncEntity.itinerary:
        if (deleted) {
          await local.itineraries.deleteCascade(id!);
        } else {
          await local.itineraries.upsert(Itinerary.fromJson(json));
          final acts = json['activities'];
          if (acts is List) {
            for (final raw in acts) {
              final a = ItineraryActivity.fromJson(asMap(raw));
              if (await _hasPending(SyncEntity.activity, a.id)) continue;
              await local.activities.upsert(a);
            }
          }
        }
      case SyncEntity.activity:
        if (deleted) {
          await local.activities.delete(id!);
        } else {
          await local.activities.upsert(ItineraryActivity.fromJson(json));
        }
      case SyncEntity.expense:
        if (deleted) {
          await local.expenses.delete(id!);
        } else {
          await local.expenses.upsert(Expense.fromJson(json));
        }
    }
    dataRevision++;
  }

  Future<bool> _hasPending(String entity, String id) => local.queue.hasAnyFor(entity, id);

  Future<void> _pull({required bool full}) async {
    final since = full ? null : await local.settings.get(_lastPullKey);
    final result = await api.pull(since: since);

    if (result.full) {
      final serverTripIds = result.trips.map((t) => t['id'].toString()).toSet();
      for (final t in await local.trips.all()) {
        if (!serverTripIds.contains(t.id) && !await _hasPending(SyncEntity.trip, t.id)) {
          await local.trips.deleteCascade(t.id);
        }
      }
      final serverExpenseIds = result.expenses.map((e) => e['id'].toString()).toSet();
      final serverItineraryIds = result.itineraries.map((e) => e['id'].toString()).toSet();
      final serverActivityIds = result.activities.map((e) => e['id'].toString()).toSet();
      for (final t in await local.trips.all()) {
        for (final e in await local.expenses.forTrip(t.id)) {
          if (!serverExpenseIds.contains(e.id) && !await _hasPending(SyncEntity.expense, e.id)) {
            await local.expenses.delete(e.id);
          }
        }
        for (final itId in await local.itineraries.idsForTrip(t.id)) {
          if (!serverItineraryIds.contains(itId) && !await _hasPending(SyncEntity.itinerary, itId)) {
            await local.itineraries.deleteCascade(itId);
            continue;
          }
          for (final a in await local.activities.forItinerary(itId)) {
            if (!serverActivityIds.contains(a.id) && !await _hasPending(SyncEntity.activity, a.id)) {
              await local.activities.delete(a.id);
            }
          }
        }
      }
    }

    for (final t in result.trips) {
      if (await _hasPending(SyncEntity.trip, t['id'].toString())) continue;
      await applyServerRecord(SyncEntity.trip, t);
    }
    for (final it in result.itineraries) {
      if (await _hasPending(SyncEntity.itinerary, it['id'].toString())) continue;
      await applyServerRecord(SyncEntity.itinerary, it);
    }
    for (final a in result.activities) {
      if (await _hasPending(SyncEntity.activity, a['id'].toString())) continue;
      await applyServerRecord(SyncEntity.activity, a);
    }
    for (final e in result.expenses) {
      if (await _hasPending(SyncEntity.expense, e['id'].toString())) continue;
      await applyServerRecord(SyncEntity.expense, e);
    }

    final saved = result.savedDestinationIds.toSet();
    for (final op in await local.queue.all()) {
      if (op.entity != SyncEntity.savedDestination) continue;
      final id = int.tryParse(op.entityId);
      if (id == null) continue;
      if (op.action == SyncAction.delete) {
        saved.remove(id);
      } else {
        saved.add(id);
      }
    }
    await local.saved.replaceAll(saved.toList());

    await local.settings.set(_lastPullKey, result.serverTime);
    dataRevision++;
  }

  Future<List<SyncConflict>> conflicts() => local.conflicts.all();

  Future<void> useServerVersion(SyncConflict c) async {
    await local.conflicts.delete(c.id!);
    await refreshCounts();
  }

  Future<void> keepMine(SyncConflict c) async {
    if (!c.canKeepMine) return useServerVersion(c);
    final serverVersion = asInt(c.serverData!['version']);
    final merged = {...c.serverData!, ...c.localData!, 'version': serverVersion};
    switch (c.entity) {
      case SyncEntity.trip:
        await local.trips.upsert(Trip.fromJson(merged));
      case SyncEntity.itinerary:
        await local.itineraries.upsert(Itinerary.fromJson(merged));
      case SyncEntity.activity:
        await local.activities.upsert(ItineraryActivity.fromJson(merged));
      case SyncEntity.expense:
        await local.expenses.upsert(Expense.fromJson(merged));
    }
    await enqueue(SyncOperation(
      opId: Uuid.v4(),
      entity: c.entity,
      action: SyncAction.update,
      entityId: c.entityId,
      parentId: c.parentId,
      baseVersion: serverVersion,
      data: c.localData,
      createdAt: DateTime.now(),
    ));
    await local.conflicts.delete(c.id!);
    dataRevision++;
    await refreshCounts();
  }

  Future<void> recordConflict({
    required String entity,
    required String entityId,
    String? parentId,
    required Map<String, dynamic>? localData,
    required Map<String, dynamic>? serverData,
  }) async {
    await local.conflicts.insert(SyncConflict(
      entity: entity,
      entityId: entityId,
      parentId: parentId,
      reason: 'version_mismatch',
      title: (localData?['title'] ?? serverData?['title'])?.toString(),
      localData: localData,
      serverData: serverData,
      createdAt: DateTime.now(),
    ));
    if (serverData != null) await applyServerRecord(entity, serverData);
    await refreshCounts();
  }

  Future<void> retryFailed() async {
    await local.queue.resetForRetry();
    await refreshCounts();
    await syncNow();
  }

  Future<void> discardPending() async {
    await local.queue.clear();
    await refreshCounts();
    await syncNow(fullPull: true);
  }

  Future<void> close() async {
    if (_closed) return;
    _enabled = false;
    _debounce?.cancel();
    _timer?.cancel();
    await _connectivitySub?.cancel();
    _connectivitySub = null;
    await waitForIdle();
    _closed = true;
  }

  @override
  void dispose() {
    _enabled = false;
    _closed = true;
    _connectivitySub?.cancel();
    _timer?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}