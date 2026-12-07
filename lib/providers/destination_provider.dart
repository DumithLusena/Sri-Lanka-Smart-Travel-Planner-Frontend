import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/network/api_exception.dart';
import '../data/models/destination.dart';
import '../data/repositories/destination_repository.dart';
import '../data/sync/sync_service.dart';
import 'auth_provider.dart';

class DestinationProvider extends ChangeNotifier {
  DestinationProvider({
    required this.repository,
    required this.sync,
    required this.auth,
  }) {
    sync.addListener(_onSync);
    auth.addListener(_onAuthChanged);
    _connectivitySub = repository.connectivity.changes.listen((online) {
      final stale = _lastUpdated == null ||
          DateTime.now().difference(_lastUpdated!) >
              const Duration(hours: 6);
      if (online && _initialised && !_loading && (_all.isEmpty || stale)) unawaited(load());
    });
  }

  StreamSubscription<bool>? _connectivitySub;

  final DestinationRepository repository;
  final SyncService sync;
  final AuthProvider auth;

  List<Destination> _all = const [];
  List<DestinationCategory> _categories = const [];
  List<int> _savedIds = const [];
  bool _loading = false;
  bool _initialised = false;
  String? _error;
  String _query = '';
  String? _categorySlug;
  DateTime? _lastUpdated;
  int _seenRevision = -1;

  List<Destination> get all => _all;
  List<DestinationCategory> get categories => _categories;
  bool get loading => _loading;
  bool get initialised => _initialised;
  String? get error => _error;
  String get query => _query;
  String? get categorySlug => _categorySlug;
  DateTime? get lastUpdated => _lastUpdated;
  bool get isFiltering => _query.isNotEmpty || _categorySlug != null;

  List<Destination> get featured => _all.where((d) => d.isFeatured).toList();

  List<Destination> get popular {
    final list = [..._all]..sort((a, b) => b.popularityScore.compareTo(a.popularityScore));
    return list.take(10).toList();
  }

  List<Destination> get filtered => _all
      .where((d) => _categorySlug == null || d.category.slug == _categorySlug)
      .where((d) => d.matches(_query))
      .toList();

  bool isSaved(int id) => auth.canUseAccountFeatures && _savedIds.contains(id);

  List<Destination> get saved {
    if (!auth.canUseAccountFeatures) return const [];
    final byId = {for (final d in _all) d.id: d};
    return _savedIds.map((id) => byId[id]).whereType<Destination>().toList();
  }

  Destination? byId(int id) {
    for (final d in _all) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<Destination> byIds(Iterable<int> ids) => ids.map(byId).whereType<Destination>().toList();

  Future<void> load({bool refresh = true}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    await _readCache();
    if (refresh) {
      try {
        final updated = await repository.refresh();
        if (updated) await _readCache();
        if (_all.isEmpty && !updated) {
          _error = 'Destinations are not available offline yet. Connect once to download them.';
        }
      } on ApiException catch (e) {
        if (_all.isEmpty) _error = e.message;
      }
    }
    _loading = false;
    _initialised = true;
    notifyListeners();
  }

  Future<void> _readCache() async {
    _all = await repository.cached();
    _categories = await repository.cachedCategories();
    _savedIds = await repository.savedIds();
    _lastUpdated = await repository.lastUpdated();
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setCategory(String? slug) {
    _categorySlug = slug == _categorySlug ? null : slug;
    notifyListeners();
  }

  void clearFilters() {
    _query = '';
    _categorySlug = null;
    notifyListeners();
  }

  Future<void> toggleSaved(int id) async {
    if (!auth.canUseAccountFeatures) {
      throw StateError('Saving destinations requires an account.');
    }
    final save = !isSaved(id);
    _savedIds = save ? [id, ..._savedIds] : _savedIds.where((x) => x != id).toList();
    notifyListeners();
    try {
      await repository.setSaved(id, save);
    } catch (_) {
      _savedIds = await repository.savedIds();
      notifyListeners();
      rethrow;
    }
  }

  void _onSync() {
    if (auth.isGuest ||
        sync.dataRevision == _seenRevision ||
        !_initialised) {
      return;
    }
    _seenRevision = sync.dataRevision;
    repository.savedIds().then((ids) {
      _savedIds = ids;
      notifyListeners();
    });
  }

  void _onAuthChanged() {
    if (!auth.canUseAccountFeatures) {
      _savedIds = const [];
      notifyListeners();
      return;
    }
    repository.savedIds().then((ids) {
      _savedIds = ids;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    sync.removeListener(_onSync);
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
