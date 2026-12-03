import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/data/models/sync_models.dart';
import 'package:sri_lanka_travel_planner/data/sync/sync_queue_coalescer.dart';

SyncOperation op(SyncAction action, {String entity = SyncEntity.trip, Map<String, dynamic>? data, int? base, SyncOpStatus status = SyncOpStatus.pending}) =>
    SyncOperation(
      localId: 1,
      opId: 'op-${action.name}',
      entity: entity,
      action: action,
      entityId: 'id-1',
      baseVersion: base,
      data: data,
      createdAt: DateTime(2027),
      status: status,
    );

void main() {
  const c = SyncQueueCoalescer();

  test('inserts when nothing is pending', () {
    expect(c.decide(null, op(SyncAction.create)).kind, CoalesceKind.insert);
  });

  test('never merges into an in-flight operation', () {
    final d = c.decide(op(SyncAction.update, status: SyncOpStatus.inFlight), op(SyncAction.update));
    expect(d.kind, CoalesceKind.insert);
  });

  test('create + update => one create with merged data', () {
    final d = c.decide(op(SyncAction.create, data: {'title': 'A', 'budget': 1}), op(SyncAction.update, data: {'title': 'B'}));
    expect(d.kind, CoalesceKind.replace);
    expect(d.operation!.action, SyncAction.create);
    expect(d.operation!.data, {'title': 'B', 'budget': 1});
  });

  test('create + delete => both removed (never reaches the server)', () {
    expect(c.decide(op(SyncAction.create), op(SyncAction.delete)).kind, CoalesceKind.removeBoth);
  });

  test('update + update keeps the original base version', () {
    final d = c.decide(op(SyncAction.update, base: 3, data: {'a': 1}), op(SyncAction.update, base: 4, data: {'b': 2}));
    expect(d.kind, CoalesceKind.replace);
    expect(d.operation!.baseVersion, 3);
    expect(d.operation!.data, {'a': 1, 'b': 2});
  });

  test('update + delete => delete based on the original version', () {
    final d = c.decide(op(SyncAction.update, base: 5, data: {'a': 1}), op(SyncAction.delete));
    expect(d.operation!.action, SyncAction.delete);
    expect(d.operation!.baseVersion, 5);
    expect(d.operation!.data, isNull);
  });

  test('anything after a pending delete is dropped', () {
    expect(c.decide(op(SyncAction.delete), op(SyncAction.update)).kind, CoalesceKind.dropIncoming);
  });

  test('saved-destination toggles cancel out or de-duplicate', () {
    const e = SyncEntity.savedDestination;
    expect(c.decide(op(SyncAction.create, entity: e), op(SyncAction.delete, entity: e)).kind, CoalesceKind.removeBoth);
    expect(c.decide(op(SyncAction.create, entity: e), op(SyncAction.create, entity: e)).kind, CoalesceKind.dropIncoming);
  });
}
