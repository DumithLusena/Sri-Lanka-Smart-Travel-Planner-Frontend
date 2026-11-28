import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class ConnectivityService extends ChangeNotifier {
  ConnectivityService({required this.baseUrl, http.Client? client}) : _client = client ?? http.Client();

  final String Function() baseUrl;
  final http.Client _client;

  bool _online = false;
  bool _checkedOnce = false;
  DateTime? _lastChecked;
  Timer? _timer;
  bool _disposed = false;

  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  bool get isOnline => _online;
  bool get isOffline => !_online;
  bool get hasChecked => _checkedOnce;
  DateTime? get lastChecked => _lastChecked;

  Stream<bool> get changes => _changes.stream;

  void start() {
    probe();
  }

  void report(bool reachable) => _set(reachable);

  Future<bool> probe() => _probe ??= _runProbe().whenComplete(() {
    _probe = null;
  });

  Future<bool>? _probe;

  Future<bool> _runProbe() async {
    var reachable = false;
    try {
      final response = await _client
          .get(Uri.parse('${baseUrl()}/health'))
          .timeout(const Duration(seconds: 5));
      reachable = response.statusCode == 200;
    } catch (_) {
      reachable = false;
    }
    _lastChecked = DateTime.now();
    _set(reachable, force: !_checkedOnce);
    _checkedOnce = true;
    _schedule();
    return reachable;
  }

  void _set(bool value, {bool force = false}) {
    if (_disposed) return;
    if (value == _online && !force) return;
    final changed = value != _online;
    _online = value;
    if (changed) _changes.add(value);
    _schedule();
    notifyListeners();
  }

  void _schedule() {
    _timer?.cancel();
    if (_disposed) return;
    _timer = Timer(
      _online ? AppConfig.connectivityProbeInterval : AppConfig.offlineProbeInterval,
      probe,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _changes.close();
    _client.close();
    super.dispose();
  }
}