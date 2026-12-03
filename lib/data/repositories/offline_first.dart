import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/utils/uuid.dart';
import '../local/local_database.dart';
import '../models/json_utils.dart';
import '../models/sync_models.dart';
import '../sync/sync_service.dart';

class ConflictException implements Exception {
  const ConflictException([this.message = 'This was changed on another device. The latest version has been loaded.']);
  final String message;
  @override
  String toString() => message;
}

abstract class OfflineFirstRepository {
  OfflineFirstRepository({required this.local, required this.sync, required this.connectivity});

  final LocalDatabase local;
  final SyncService sync;
  final ConnectivityService connectivity;

  SyncOperation operation({
    required String entity,
    required SyncAction action,
    required String entityId,
    String? parentId,
    int? baseVersion,
    Map<String, dynamic>? data,
  }) =>
      SyncOperation(
        opId: Uuid.v4(),
        entity: entity,
        action: action,
        entityId: entityId,
        parentId: parentId,
        baseVersion: baseVersion,
        data: data,
        createdAt: DateTime.now(),
      );

  Future<T?> sendOrQueue<T>({
    required SyncOperation op,
    required Future<T> Function() remote,
    Future<void> Function()? revert,
  }) async {
    final canSendNow = connectivity.isOnline && await local.queue.count() == 0;
    if (canSendNow) {
      try {
        return await remote();
      } on ApiException catch (e) {
        if (e.isRetryable) {
          await sync.enqueue(op);
          return null;
        }
        if (e.isVersionConflict) {
          final current = e.details is Map ? asMap((e.details as Map)['current']) : null;
          await sync.recordConflict(
            entity: op.entity,
            entityId: op.entityId,
            parentId: op.parentId,
            localData: op.data,
            serverData: current == null || current.isEmpty ? null : current,
          );
          throw const ConflictException();
        }
        if (e.isNotFound && op.action == SyncAction.delete) return null;
        if (revert != null) await revert();
        rethrow;
      }
    }
    await sync.enqueue(op);
    return null;
  }
}
