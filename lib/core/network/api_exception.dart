class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code = 'UNKNOWN',
    this.details,
    this.isNetworkError = false,
    this.isTimeout = false,
    this.retryAfterSeconds,
  });

  factory ApiException.network([String? detail]) => ApiException(
    message: 'Cannot reach the server. Check your connection — changes are saved on this device.',
    code: 'NETWORK_ERROR',
    isNetworkError: true,
    details: detail,
  );

  factory ApiException.timeout() => const ApiException(
    message: 'The server took too long to respond. Please try again.',
    code: 'TIMEOUT',
    isNetworkError: true,
    isTimeout: true,
  );

  final String message;
  final int? statusCode;
  final String code;
  final dynamic details;
  final bool isNetworkError;
  final bool isTimeout;
  final int? retryAfterSeconds;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404 || statusCode == 410;
  bool get isVersionConflict => code == 'VERSION_CONFLICT';
  bool get isValidation => code == 'VALIDATION_ERROR';
  bool get isServerError => (statusCode ?? 0) >= 500;

  bool get isRetryable => isNetworkError || isServerError || statusCode == 429;

  bool get templateFallbackAvailable =>
      details is Map && (details as Map)['templateAvailable'] == true;

  Map<String, String> get fieldErrors {
    final result = <String, String>{};
    final d = details;
    if (d is List) {
      for (final item in d) {
        if (item is Map && item['field'] != null) {
          result.putIfAbsent(item['field'].toString(), () => item['message']?.toString() ?? 'Invalid value');
        }
      }
    }
    return result;
  }

  String get displayMessage {
    final fields = fieldErrors;
    if (isValidation && fields.isNotEmpty) return fields.values.first;
    return message;
  }

  @override
  String toString() => 'ApiException($statusCode $code: $message)';
}
