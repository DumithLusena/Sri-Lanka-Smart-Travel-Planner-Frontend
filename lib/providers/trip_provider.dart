import 'package:flutter/foundation.dart';
import '../data/models/trip.dart';
import '../data/repositories/trip_repository.dart';
import '../data/sync/sync_service.dart';

class TripProvider extends ChangeNotifier {
  TripProvider({required this.repository, required this.sync}) {
    sync.addListener(_onSync);
  }

  final TripRepository repository;
  final SyncService sync;

  List<Trip> _trips = const [];
  Map<String, double> _spent = const {};
  bool _loading = false;
  bool _loaded = false;
  int _seenRevision = -1;

  List<Trip> get trips => _trips;
  bool get loading => _loading;
  bool get loaded => _loaded;

  double spentFor(String tripId) => _spent[tripId] ?? 0;

  List<Trip> byStatus(TripStatus status) {
    final today = DateTime.now();
    final list = _trips.where((t) => t.statusOn(today) == status).toList();
    if (status == TripStatus.completed) list.sort((a, b) => b.endDate.compareTo(a.endDate));
    return list;
  }

  Trip? get nextTrip {
    final ongoing = byStatus(TripStatus.ongoing);
    if (ongoing.isNotEmpty) return ongoing.first;
    final upcoming = byStatus(TripStatus.upcoming);
    return upcoming.isEmpty ? null : upcoming.first;
  }

  Trip? byId(String id) {
    for (final t in _trips) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> load() async {
    _loading = !_loaded;
    if (_loading) notifyListeners();
    _trips = await repository.trips();
    _spent = await repository.spentByTrip();
    _loading = false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    await sync.syncNow();
    await load();
  }

  Future<Trip> create(Trip trip) async {
    final saved = await repository.createTrip(trip);
    await load();
    return saved;
  }

  Future<Trip> update(Trip trip) async {
    try {
      return await repository.updateTrip(trip);
    } finally {
      await load();
    }
  }

  Future<void> delete(Trip trip) async {
    await repository.deleteTrip(trip);
    await load();
  }

  void _onSync() {
    if (sync.dataRevision == _seenRevision || !_loaded) return;
    _seenRevision = sync.dataRevision;
    load();
  }

  @override
  void dispose() {
    sync.removeListener(_onSync);
    super.dispose();
  }
}
