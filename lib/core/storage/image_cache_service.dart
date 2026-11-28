import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../data/local/daos.dart';

class ImageCacheService {
  ImageCacheService({required this.dao, http.Client? client}) : _client = client ?? http.Client();

  final ImageCacheDao dao;
  final http.Client _client;

  static const int _memoryEntries = 40;
  final LinkedHashMap<String, Uint8List> _memory = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _inFlight = {};
  final Map<String, DateTime> _failedAt = {};

  Uint8List? peek(String url) => _memory[url];

  Future<Uint8List?> load(String url) {
    final hit = _memory.remove(url);
    if (hit != null) {
      _memory[url] = hit;
      return Future.value(hit);
    }

    return _inFlight[url] ??= _load(url).whenComplete(() {
      _inFlight.remove(url);
    });
  }

  Future<Uint8List?> _load(String url) async {
    final stored = await dao.get(url);
    if (stored != null) {
      _remember(url, stored);
      return stored;
    }
    final failed = _failedAt[url];
    if (failed != null && DateTime.now().difference(failed) < const Duration(minutes: 2)) return null;
    if (!url.startsWith('http')) return null;
    try {
      final response = await _client.get(Uri.parse(url)).timeout(const Duration(seconds: 20));
      final type = response.headers['content-type'] ?? '';
      if (response.statusCode == 200 && type.startsWith('image/') && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        await dao.put(url, bytes);
        _remember(url, bytes);
        return bytes;
      }
    } catch (_) {

    }
    _failedAt[url] = DateTime.now();
    return null;
  }

  void _remember(String url, Uint8List bytes) {
    _memory[url] = bytes;
    while (_memory.length > _memoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  Future<int> sizeBytes() => dao.sizeBytes();

  Future<void> clear() async {
    _memory.clear();
    _failedAt.clear();
    await dao.clear();
  }
}
