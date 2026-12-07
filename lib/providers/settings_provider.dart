import 'package:flutter/material.dart';
import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/connectivity_service.dart';
import '../data/local/daos.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({required this.dao, required this.apiClient, required this.connectivity});

  static const _themeKey = 'theme_mode';
  static const _onboardingKey = 'onboarding_seen';
  static const _apiUrlKey = 'api_base_url';
  static const _guestModeKey = 'guest_mode';

  final SettingsDao dao;
  final ApiClient apiClient;
  final ConnectivityService connectivity;

  ThemeMode _themeMode = ThemeMode.system;
  bool _onboardingSeen = false;
  bool _guestMode = false;
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  bool get onboardingSeen => _onboardingSeen;
  bool get guestMode => _guestMode;
  bool get loaded => _loaded;
  String get apiBaseUrl => apiClient.baseUrl;
  bool get usingCustomApiUrl => apiClient.baseUrl != AppConfig.defaultApiBaseUrl;

  Future<void> load() async {
    final theme = await dao.get(_themeKey);
    _themeMode = ThemeMode.values.firstWhere((m) => m.name == theme, orElse: () => ThemeMode.system);
    _onboardingSeen = await dao.get(_onboardingKey) == 'true';
    _guestMode = await dao.get(_guestModeKey) == 'true';
    final url = await dao.get(_apiUrlKey);
    if (url != null && url.isNotEmpty) apiClient.baseUrl = url;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await dao.set(_themeKey, mode.name);
  }

  Future<void> completeOnboarding() async {
    _onboardingSeen = true;
    notifyListeners();
    await dao.set(_onboardingKey, 'true');
  }

  Future<void> setGuestMode(bool value) async {
    _guestMode = value;
    await dao.set(_guestModeKey, value ? 'true' : null);
    notifyListeners();
  }

  Future<bool> setApiBaseUrl(String? url) async {
    final value = (url == null || url.trim().isEmpty) ? AppConfig.defaultApiBaseUrl : url.trim();
    apiClient.baseUrl = value;
    await dao.set(_apiUrlKey, value == AppConfig.defaultApiBaseUrl ? null : value);
    notifyListeners();
    return connectivity.probe();
  }
}
