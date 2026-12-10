import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const String appName = 'Smart Travel Planner';
  static const String appShortName = 'Lanka Planner';
  static const String appVersion = '1.0.0';

  static const String _definedBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const String _productionApiBaseUrl =
      'https://sri-lanka-smart-travel-planner-back.vercel.app/api';

  static String get defaultApiBaseUrl {
    if (_definedBaseUrl.isNotEmpty) return _definedBaseUrl;
    if (kReleaseMode) return _productionApiBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  static const Duration requestTimeout = Duration(seconds: 15);
  static const Duration aiRequestTimeout = Duration(seconds: 75);
  static const Duration connectivityProbeInterval = Duration(seconds: 20);
  static const Duration offlineProbeInterval = Duration(seconds: 8);
  static const int maxSyncAttempts = 6;
}