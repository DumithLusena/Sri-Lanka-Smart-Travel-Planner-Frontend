import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeServer {
  bool online = true;
  bool failPushWith500 = false;
  final List<http.Request> requests = [];
  final Map<String, Map<String, dynamic>> trips = {};
  final Map<String, Map<String, dynamic>> expenses = {};
  final Map<String, Map<String, dynamic>> itineraries = {};
  final Map<String, Map<String, dynamic>> activities = {};
  int _clock = 0;

  http.Client get client => MockClient(_handle);

  String _now() => DateTime.utc(2027, 1, 1).add(Duration(seconds: ++_clock)).toIso8601String();

  http.Response _json(int status, Object body) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  http.Response _ok(Object? data, [int status = 200]) => _json(status, {'success': true, 'data': data});

  Map<String, Map<String, dynamic>> _store(String entity) => switch (entity) {
        'trip' => trips,
        'expense' => expenses,
        'itinerary' => itineraries,
        'activity' => activities,
        _ => <String, Map<String, dynamic>>{},
      };

  void editOnServer(String entity, String id, Map<String, dynamic> changes) {
    final rec = _store(entity)[id]!;
    rec.addAll(changes);
    rec['version'] = (rec['version'] as int) + 1;
    rec['updatedAt'] = _now();
  }

  void deleteOnServer(String entity, String id) {
    final rec = _store(entity)[id]!;
    rec['deletedAt'] = _now();
    rec['version'] = (rec['version'] as int) + 1;
  }

  Future<http.Response> _handle(http.Request r) async {
    if (!online) throw http.ClientException('Connection refused', r.url);
    requests.add(r);
    final path = r.url.path.replaceFirst('/api', '');
    final body = r.body.isEmpty ? <String, dynamic>{} : (jsonDecode(r.body) as Map).cast<String, dynamic>();

    if (path == '/health') return _ok({'status': 'ok'});
    if (path == '/sync/push' && r.method == 'POST') return _push(body);
    if (path == '/sync/pull') return _pull(r.url.queryParameters['since']);

    final tripMatch = RegExp(r'^/trips/([^/]+)$').firstMatch(path);
    if (path == '/trips' && r.method == 'POST') {
      final rec = _create('trip', body['id'] as String, body, null);
      return _ok(rec, 201);
    }
    if (tripMatch != null && r.method == 'PUT') return _update('trip', tripMatch.group(1)!, body, body['version'] as int?);
    if (tripMatch != null && r.method == 'DELETE') {
      final rec = trips[tripMatch.group(1)];
      if (rec != null) rec['deletedAt'] = _now();
      return http.Response('', 204);
    }
    final expMatch = RegExp(r'^/trips/([^/]+)/expenses$').firstMatch(path);
    if (expMatch != null && r.method == 'POST') {
      return _ok(_create('expense', body['id'] as String, body, expMatch.group(1)), 201);
    }
    return _json(404, {'success': false, 'error': {'code': 'ROUTE_NOT_FOUND', 'message': 'not found'}});
  }

  Map<String, dynamic> _create(String entity, String id, Map<String, dynamic> data, String? parentId) {
    final store = _store(entity);
    final existing = store[id];
    if (existing != null) return existing;
    final rec = <String, dynamic>{...data, 'id': id, 'version': 1, 'updatedAt': _now(), 'deletedAt': null};
    rec.remove('activities');
    if (entity == 'expense') rec['tripId'] = parentId;
    if (entity == 'itinerary') {
      rec['tripId'] = parentId;
      final acts = (data['activities'] as List? ?? const []).cast<Map>();
      rec['activities'] = [
        for (final a in acts) _create('activity', a['id'] as String, a.cast<String, dynamic>(), id),
      ];
    }
    if (entity == 'activity') rec['itineraryId'] = parentId;
    store[id] = rec;
    return rec;
  }

  http.Response _update(String entity, String id, Map<String, dynamic> data, int? baseVersion) {
    final rec = _store(entity)[id];
    if (rec == null) return _json(404, {'success': false, 'error': {'code': 'NOT_FOUND', 'message': 'not found'}});
    if (baseVersion != null && baseVersion != rec['version']) {
      return _json(409, {
        'success': false,
        'error': {'code': 'VERSION_CONFLICT', 'message': 'changed', 'details': {'current': rec}},
      });
    }
    final changes = Map<String, dynamic>.from(data)..remove('version');
    rec.addAll(changes);
    rec['version'] = (rec['version'] as int) + 1;
    rec['updatedAt'] = _now();
    return _ok(rec);
  }

  http.Response _push(Map<String, dynamic> body) {
    if (failPushWith500) {
      return _json(500, {'success': false, 'error': {'code': 'INTERNAL_ERROR', 'message': 'boom'}});
    }
    final results = <Map<String, dynamic>>[];
    for (final raw in (body['operations'] as List).cast<Map>()) {
      final op = raw.cast<String, dynamic>();
      final entity = op['entity'] as String;
      final id = op['entityId'] as String;
      final base = {'opId': op['opId'], 'entity': entity, 'action': op['action'], 'entityId': id};
      if (entity == 'saved_destination') {
        results.add({...base, 'status': 'applied', 'record': {'destinationId': int.parse(id)}});
        continue;
      }
      final store = _store(entity);
      final data = (op['data'] as Map?)?.cast<String, dynamic>() ?? {};
      switch (op['action']) {
        case 'create':
          results.add({...base, 'status': 'applied', 'record': _create(entity, id, data, op['parentId'] as String?)});
        case 'update':
          final rec = store[id];
          if (rec == null) {
            results.add({...base, 'status': 'rejected', 'reason': 'not_found'});
          } else if (rec['deletedAt'] != null) {
            results.add({...base, 'status': 'conflict', 'reason': 'deleted_on_server', 'serverRecord': rec});
          } else if (op['baseVersion'] != null && op['baseVersion'] != rec['version']) {
            results.add({...base, 'status': 'conflict', 'reason': 'version_mismatch', 'serverRecord': Map.of(rec)});
          } else {
            rec.addAll(data);
            rec['version'] = (rec['version'] as int) + 1;
            rec['updatedAt'] = _now();
            results.add({...base, 'status': 'applied', 'record': Map.of(rec)});
          }
        case 'delete':
          final rec = store[id];
          if (rec != null) {
            rec['deletedAt'] = _now();
            rec['version'] = (rec['version'] as int) + 1;
          }
          results.add({...base, 'status': 'applied', 'record': null});
      }
    }
    return _ok({'serverTime': _now(), 'results': results});
  }

  http.Response _pull(String? since) {
    List<Map<String, dynamic>> pick(Map<String, Map<String, dynamic>> s) => s.values
        .where((r) => since == null ? r['deletedAt'] == null : (r['updatedAt'] as String).compareTo(since) >= 0 || r['deletedAt'] != null)
        .map((r) => Map<String, dynamic>.from(r)..remove('activities'))
        .toList();
    return _ok({
      'serverTime': _now(),
      'full': since == null,
      'trips': pick(trips),
      'itineraries': pick(itineraries),
      'activities': pick(activities),
      'expenses': pick(expenses),
      'savedDestinationIds': <int>[],
    });
  }

  int countRequests(String method, String pathSuffix) =>
      requests.where((r) => r.method == method && r.url.path.endsWith(pathSuffix)).length;
}
