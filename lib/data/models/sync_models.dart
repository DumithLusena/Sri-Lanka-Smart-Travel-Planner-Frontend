import 'dart:convert';
import 'json_utils.dart';

class SyncEntity {
  SyncEntity._();
  static const trip = 'trip';
  static const itinerary = 'itinerary';
  static const activity = 'activity';
  static const expense = 'expense';
  static const savedDestination = 'saved_destination';
}

enum SyncAction { create, update, delete }

enum SyncOpStatus { pending, inFlight, failed }

class SyncOperation {
  const SyncOperation({
    required this.opId,
    required this.entity,
    required this.action,
    required this.entityId,
    required this.createdAt,
    this.localId,
    this.parentId,
    this.baseVersion,
    this.data,
    this.attempts = 0,
    this.lastError,
    this.nextAttemptAt,
    this.status = SyncOpStatus.pending,
  });

  final int? localId;
  final String opId;
  final String entity;
  final SyncAction action;
  final String entityId;
  final String? parentId;

  final int? baseVersion;
  final Map<String, dynamic>? data;
  final DateTime createdAt;
  final int attempts;
  final String? lastError;
  final DateTime? nextAttemptAt;
  final SyncOpStatus status;

  SyncOperation copyWith({
    String? opId,
    SyncAction? action,
    int? baseVersion,
    Map<String, dynamic>? data,
    bool clearData = false,
    int? attempts,
    String? lastError,
    DateTime? nextAttemptAt,
    SyncOpStatus? status,
  }) =>
      SyncOperation(
        localId: localId,
        opId: opId ?? this.opId,
        entity: entity,
        action: action ?? this.action,
        entityId: entityId,
        parentId: parentId,
        baseVersion: baseVersion ?? this.baseVersion,
        data: clearData ? null : (data ?? this.data),
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        lastError: lastError ?? this.lastError,
        nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
        status: status ?? this.status,
      );

  Map<String, dynamic> toPushJson() => {
        'opId': opId,
        'entity': entity,
        'action': action.name,
        'entityId': entityId,
        if (parentId != null) 'parentId': parentId,
        if (baseVersion != null && baseVersion! > 0) 'baseVersion': baseVersion,
        if (data != null) 'data': data,
        'clientTimestamp': createdAt.toUtc().toIso8601String(),
  };

  Map<String, Object?> toDb() => {
        if (localId != null) 'id': localId,
        'op_id': opId,
        'entity': entity,
        'action': action.name,
        'entity_id': entityId,
        'parent_id': parentId,
        'base_version': baseVersion,
        'payload': data == null ? null : jsonEncode(data),
        'created_at': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        'last_error': lastError,
        'next_attempt_at': nextAttemptAt?.toUtc().toIso8601String(),
        'status': status.name,
  };

  factory SyncOperation.fromDb(Map<String, Object?> row) => SyncOperation(
        localId: row['id'] as int?,
        opId: row['op_id'] as String,
        entity: row['entity'] as String,
        action: SyncAction.values.byName(row['action'] as String),
        entityId: row['entity_id'] as String,
        parentId: row['parent_id'] as String?,
        baseVersion: row['base_version'] as int?,
        data: row['payload'] == null ? null : asMap(row['payload']),
        createdAt: asDateTimeOrNull(row['created_at']) ?? DateTime.now(),
        attempts: asInt(row['attempts']),
        lastError: row['last_error'] as String?,
        nextAttemptAt: asDateTimeOrNull(row['next_attempt_at']),
        status: SyncOpStatus.values.firstWhere(
          (s) => s.name == row['status'],
          orElse: () => SyncOpStatus.pending,
        ),
  );
}

class SyncResult {
  const SyncResult({
    required this.opId,
    required this.status,
    this.reason,
    this.message,
    this.record,
    this.serverRecord,
    this.originalStatus,
  });

  final String opId;
  final String status;
  final String? reason;
  final String? message;
  final Map<String, dynamic>? record;
  final Map<String, dynamic>? serverRecord;
  final String? originalStatus;

  String get effectiveStatus => status == 'duplicate' ? (originalStatus ?? 'applied') : status;

  factory SyncResult.fromJson(Map<String, dynamic> json) => SyncResult(
        opId: json['opId'].toString(),
        status: json['status'].toString(),
        reason: asStringOrNull(json['reason']),
        message: asStringOrNull(json['message']),
        record: json['record'] == null ? null : asMap(json['record']),
        serverRecord: json['serverRecord'] == null ? null : asMap(json['serverRecord']),
        originalStatus: asStringOrNull(json['originalStatus']),
  );
}

class SyncConflict {
  const SyncConflict({
    required this.entity,
    required this.entityId,
    required this.reason,
    required this.createdAt,
    this.id,
    this.title,
    this.localData,
    this.serverData,
    this.parentId,
  });

  final int? id;
  final String entity;
  final String entityId;
  final String? parentId;
  final String reason;
  final String? title;
  final Map<String, dynamic>? localData;
  final Map<String, dynamic>? serverData;
  final DateTime createdAt;

  bool get canKeepMine => reason == 'version_mismatch' && serverData != null && localData != null;

  String get description => switch (reason) {
        'version_mismatch' => 'Changed on another device while you were offline. The latest version was kept.',
        'deleted_on_server' => 'Deleted on another device, so your offline edit could not be applied.',
        _ => 'The server could not accept this change (${reason.replaceAll('_', ' ')}).',
  };

  Map<String, Object?> toDb() => {
        if (id != null) 'id': id,
        'entity': entity,
        'entity_id': entityId,
        'parent_id': parentId,
        'reason': reason,
        'title': title,
        'local_data': localData == null ? null : jsonEncode(localData),
        'server_data': serverData == null ? null : jsonEncode(serverData),
        'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory SyncConflict.fromDb(Map<String, Object?> row) => SyncConflict(
        id: row['id'] as int?,
        entity: row['entity'] as String,
        entityId: row['entity_id'] as String,
        parentId: row['parent_id'] as String?,
        reason: row['reason'] as String,
        title: row['title'] as String?,
        localData: row['local_data'] == null ? null : asMap(row['local_data']),
        serverData: row['server_data'] == null ? null : asMap(row['server_data']),
        createdAt: asDateTimeOrNull(row['created_at']) ?? DateTime.now(),
  );
}
