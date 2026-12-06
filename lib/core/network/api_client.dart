import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'api_exception.dart';

class ApiResponse {
  const ApiResponse({required this.statusCode, this.data, this.meta});
  final int statusCode;
  final dynamic data;
  final Map<String, dynamic>? meta;

  Map<String, dynamic> get map => (data as Map).cast<String, dynamic>();
  List<Map<String, dynamic>> get list =>
      (data as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
}

typedef TokenProvider = Future<String?> Function();

class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenProvider,
    http.Client? httpClient,
    this.onUnauthorized,
    this.onReachability,
  })  : _baseUrl = _normalise(baseUrl),
        _http = httpClient ?? http.Client();

  final http.Client _http;
  final TokenProvider tokenProvider;
  void Function()? onUnauthorized;
  void Function(bool reachable)? onReachability;

  String _baseUrl;
  String get baseUrl => _baseUrl;
  set baseUrl(String value) => _baseUrl = _normalise(value);

  static String _normalise(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

  Future<ApiResponse> get(String path, {Map<String, String>? query, bool auth = true, Duration? timeout}) =>
      _send('GET', path, query: query, auth: auth, timeout: timeout);

  Future<ApiResponse> post(String path, {Object? body, bool auth = true, Duration? timeout}) =>
      _send('POST', path, body: body, auth: auth, timeout: timeout);

  Future<ApiResponse> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required String filePath,
    bool auth = true,
    Duration? timeout,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path, null));
    request.headers['Accept'] = 'application/json';
    request.fields.addAll(fields);
    request.files.add(await http.MultipartFile.fromPath(fileField, filePath));
    if (auth) {
      final token = await tokenProvider();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
    }

    late http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request))
          .timeout(timeout ?? AppConfig.requestTimeout);
    } on TimeoutException {
      onReachability?.call(false);
      throw ApiException.timeout();
    } on http.ClientException catch (e) {
      onReachability?.call(false);
      throw ApiException.network(e.message);
    } catch (e) {
      onReachability?.call(false);
      throw ApiException.network(e.toString());
    }

    onReachability?.call(true);
    return _handle(response, auth: auth);
  }

  Future<ApiResponse> put(String path, {Object? body, bool auth = true}) =>
      _send('PUT', path, body: body, auth: auth);

  Future<ApiResponse> patch(String path, {Object? body, bool auth = true}) =>
      _send('PATCH', path, body: body, auth: auth);

  Future<ApiResponse> delete(String path, {Map<String, String>? query, bool auth = true}) =>
      _send('DELETE', path, query: query, auth: auth);

  Uri _uri(String path, Map<String, String>? query) {
    final uri = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<ApiResponse> _send(
      String method,
      String path, {
        Map<String, String>? query,
        Object? body,
        bool auth = true,
        Duration? timeout,
      }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (auth) {
      final token = await tokenProvider();
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    }

    final uri = _uri(path, query);
    final encoded = body == null ? null : jsonEncode(body);
    late http.Response response;
    try {
      final Future<http.Response> future = switch (method) {
        'GET' => _http.get(uri, headers: headers),
        'POST' => _http.post(uri, headers: headers, body: encoded),
        'PUT' => _http.put(uri, headers: headers, body: encoded),
        'PATCH' => _http.patch(uri, headers: headers, body: encoded),
        'DELETE' => _http.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported method $method'),
      };
      response = await future.timeout(timeout ?? AppConfig.requestTimeout);
    } on TimeoutException {
      onReachability?.call(false);
      throw ApiException.timeout();
    } on http.ClientException catch (e) {
      onReachability?.call(false);
      throw ApiException.network(e.message);
    } on ArgumentError {
      rethrow;
    } catch (e) {
      onReachability?.call(false);
      throw ApiException.network(e.toString());
    }

    onReachability?.call(true);
    return _handle(response, auth: auth);
  }

  ApiResponse _handle(http.Response response, {required bool auth}) {
    final status = response.statusCode;
    if (status == 204 || response.body.isEmpty) {
      if (status >= 200 && status < 300) return ApiResponse(statusCode: status);
    }

    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) json = decoded.cast<String, dynamic>();
    } catch (_) {
      json = null;
    }

    if (status >= 200 && status < 300) {
      return ApiResponse(
        statusCode: status,
        data: json?['data'],
        meta: (json?['meta'] as Map?)?.cast<String, dynamic>(),
      );
    }

    final error = (json?['error'] as Map?)?.cast<String, dynamic>();
    final exception = ApiException(
      statusCode: status,
      code: error?['code']?.toString() ?? 'HTTP_$status',
      message: error?['message']?.toString() ?? _defaultMessage(status),
      details: error?['details'],
      retryAfterSeconds: int.tryParse(response.headers['retry-after'] ?? ''),
    );
    if (status == 401 && auth) onUnauthorized?.call();
    throw exception;
  }

  static String _defaultMessage(int status) {
    if (status >= 500) return 'The server had a problem. Please try again shortly.';
    if (status == 404) return 'Not found.';
    if (status == 429) return 'Too many requests. Please wait a moment.';
    return 'Request failed ($status).';
  }

  void close() => _http.close();
}
