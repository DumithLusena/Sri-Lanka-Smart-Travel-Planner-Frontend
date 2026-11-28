import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sri_lanka_travel_planner/core/network/api_client.dart';
import 'package:sri_lanka_travel_planner/core/network/api_exception.dart';
import 'package:sri_lanka_travel_planner/data/models/ai_plan.dart';
import 'package:sri_lanka_travel_planner/data/remote/remote_apis.dart';

ApiClient client(MockClientHandler handler, {void Function()? onUnauthorized, void Function(bool)? onReach}) => ApiClient(
  baseUrl: 'http://api.test/api/',
  tokenProvider: () async => 'jwt-123',
  httpClient: MockClient(handler),
  onUnauthorized: onUnauthorized,
  onReachability: onReach,
);

http.Response json(int status, Object body) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  test('unwraps the success envelope and sends the bearer token', () async {
    late http.Request seen;
    final c = client((r) async {
      seen = r;
      return json(200, {'success': true, 'data': [{'id': 1}], 'meta': {'total': 1}});
    });
    final res = await c.get('/destinations', query: {'limit': '5'});
    expect(seen.url.toString(), 'http://api.test/api/destinations?limit=5');
    expect(seen.headers['Authorization'], 'Bearer jwt-123');
    expect(res.list.single['id'], 1);
    expect(res.meta!['total'], 1);
  });

  test('maps error envelopes to ApiException with field errors', () async {
    final c = client((r) async => json(422, {
      'success': false,
      'error': {
        'code': 'VALIDATION_ERROR',
        'message': 'One or more fields are invalid',
        'details': [{'field': 'email', 'message': 'Enter a valid email address'}],
      },
    }));
    try {
      await c.post('/auth/register', body: {}, auth: false);
      fail('should throw');
    } on ApiException catch (e) {
      expect(e.statusCode, 422);
      expect(e.isValidation, isTrue);
      expect(e.fieldErrors, {'email': 'Enter a valid email address'});
      expect(e.displayMessage, 'Enter a valid email address');
      expect(e.isRetryable, isFalse);
    }
  });

  test('401 on an authenticated call triggers the unauthorised handler', () async {
    var called = 0;
    final c = client((r) async => json(401, {'success': false, 'error': {'code': 'TOKEN_EXPIRED', 'message': 'expired'}}),
        onUnauthorized: () => called++);
    await expectLater(c.get('/trips'), throwsA(isA<ApiException>()));
    expect(called, 1);
    await expectLater(c.post('/auth/login', body: {}, auth: false), throwsA(isA<ApiException>()));
    expect(called, 1);
  });

  test('network failures are retryable and report unreachability', () async {
    final reach = <bool>[];
    final c = client((r) async => throw http.ClientException('refused'), onReach: reach.add);
    try {
      await c.get('/trips');
      fail('should throw');
    } on ApiException catch (e) {
      expect(e.isNetworkError, isTrue);
      expect(e.isRetryable, isTrue);
    }
    expect(reach, [false]);
  });

  test('AI failures expose whether a template plan can be offered', () async {
    final c = client((r) async => json(503, {
      'success': false,
      'error': {'code': 'AI_NOT_CONFIGURED', 'message': 'not configured', 'details': {'templateAvailable': true}},
    }));
    final api = AiApi(c);
    try {
      await api.generate(AiPlanRequest(
        startLocation: 'Colombo', startDate: DateTime(2027, 1, 1), endDate: DateTime(2027, 1, 2),
        travellers: 1, budget: 0, interests: const ['culture'], travelStyle: 'budget',
      ));
      fail('should throw');
    } on ApiException catch (e) {
      expect(e.code, 'AI_NOT_CONFIGURED');
      expect(e.templateFallbackAvailable, isTrue);
    }
  });

  test('204 responses return no data', () async {
    final c = client((r) async => http.Response('', 204));
    final res = await c.delete('/trips/x');
    expect(res.statusCode, 204);
    expect(res.data, isNull);
  });
}
