import '../models/sync_models.dart';

enum CoalesceKind {
  insert,
  replace,
  removeBoth,
  dropIncoming,
}

class CoalesceDecision {
  const CoalesceDecision(this.kind, [this.operation]);
  final CoalesceKind kind;
  final SyncOperation? operation;
}

class SyncQueueCoalescer {
  const SyncQueueCoalescer();

  CoalesceDecision decide(SyncOperation? pending, SyncOperation incoming) {
    if (pending == null || pending.status == SyncOpStatus.inFlight) {
      return CoalesceDecision(CoalesceKind.insert, incoming);
    }
    assert(pending.entity == incoming.entity && pending.entityId == incoming.entityId);

    if (incoming.entity == SyncEntity.savedDestination) {
      if (pending.action == incoming.action) return const CoalesceDecision(CoalesceKind.dropIncoming);
      return const CoalesceDecision(CoalesceKind.removeBoth);
    }

    switch (pending.action) {
      case SyncAction.create:
        switch (incoming.action) {
          case SyncAction.create:
          case SyncAction.update:
            return CoalesceDecision(
              CoalesceKind.replace,
              pending.copyWith(data: _merge(pending.data, incoming.data)),
            );
          case SyncAction.delete:
            return const CoalesceDecision(CoalesceKind.removeBoth);
        }
      case SyncAction.update:
        switch (incoming.action) {
          case SyncAction.create:
          case SyncAction.update:
            return CoalesceDecision(
              CoalesceKind.replace,
              pending.copyWith(data: _merge(pending.data, incoming.data)),
            );
          case SyncAction.delete:
            return CoalesceDecision(
              CoalesceKind.replace,
              pending.copyWith(action: SyncAction.delete, clearData: true),
            );
        }
      case SyncAction.delete:
        return const CoalesceDecision(CoalesceKind.dropIncoming);
    }
  }

  static Map<String, dynamic>? _merge(Map<String, dynamic>? a, Map<String, dynamic>? b) {
    if (a == null) return b == null ? null : Map<String, dynamic>.from(b);
    return {...a, ...?b};
  }
}
