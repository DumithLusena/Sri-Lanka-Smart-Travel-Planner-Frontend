import 'package:flutter/foundation.dart';
import '../core/utils/uuid.dart';
import '../data/models/expense.dart';
import '../data/models/itinerary.dart';
import '../data/models/trip.dart';
import '../data/repositories/trip_repository.dart';
import '../data/sync/sync_service.dart';

class TripWorkspace extends ChangeNotifier {
  TripWorkspace({required this.tripId, required this.repository, required this.sync}) {
    sync.addListener(_onSync);
  }

  final String tripId;
  final TripRepository repository;
  final SyncService sync;

  Trip? _trip;
  Itinerary? _itinerary;
  List<ItineraryActivity> _activities = const [];
  List<Expense> _expenses = const [];
  bool _loading = true;
  bool _missing = false;
  int _seenRevision = -1;

  Trip? get trip => _trip;
  Itinerary? get itinerary => _itinerary;
  List<ItineraryActivity> get activities => _activities;
  List<Expense> get expenses => _expenses;
  bool get loading => _loading;

  bool get missing => _missing;

  BudgetSummary? get budget => _trip == null ? null : BudgetSummary.compute(_trip!, _expenses);

  List<ItineraryDay> get days => _trip == null
      ? const []
      : ItineraryDay.group(_activities, dayCount: _trip!.durationDays, startDate: _trip!.startDate);

  Future<void> load() async {
    _trip = await repository.trip(tripId);
    _missing = _trip == null;
    if (_trip != null) {
      _itinerary = await repository.itineraryForTrip(tripId);
      _activities = _itinerary == null ? const [] : await repository.activities(_itinerary!.id);
      _expenses = await repository.expenses(tripId);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> updateTrip(Trip updated) async {
    try {
      await repository.updateTrip(updated);
    } finally {
      await load();
    }
  }

  Future<void> setBudget(double budget) async {
    if (_trip == null) return;
    await updateTrip(_trip!.copyWith(budget: budget));
  }

  Future<void> deleteTrip() async {
    if (_trip == null) return;
    await repository.deleteTrip(_trip!);
    _missing = true;
    notifyListeners();
  }

  Future<Itinerary> ensureItinerary() async {
    if (_itinerary != null) return _itinerary!;
    final it = Itinerary(
      id: Uuid.v4(),
      tripId: tripId,
      title: '${_trip?.title ?? 'Trip'} itinerary',
      source: ItinerarySource.manual,
    );
    _itinerary = await repository.saveItinerary(it, const []);
    await load();
    return _itinerary!;
  }

  Future<void> replaceItinerary(Itinerary it, List<ItineraryActivity> items) async {
    await repository.saveItinerary(it, items);
    await load();
  }

  Future<void> renameItinerary(String title, String? summary) async {
    if (_itinerary == null) return;
    try {
      await repository.renameItinerary(_itinerary!, title, summary);
    } finally {
      await load();
    }
  }

  Future<void> deleteItinerary() async {
    if (_itinerary == null) return;
    await repository.deleteItinerary(_itinerary!);
    await load();
  }

  Future<void> saveActivity(ItineraryActivity a, {required bool isNew}) async {
    try {
      if (isNew) {
        await repository.addActivity(a);
      } else {
        await repository.updateActivity(a);
      }
    } finally {
      await load();
    }
  }

  Future<void> toggleCompleted(ItineraryActivity a) => saveActivity(a.copyWith(isCompleted: !a.isCompleted), isNew: false);

  Future<void> deleteActivity(ItineraryActivity a) async {
    await repository.deleteActivity(a);
    await load();
  }

  Future<void> reorderWithinDay(int dayNumber, int oldIndex, int newIndex) async {
    final day = days.firstWhere((d) => d.dayNumber == dayNumber);
    final items = [...day.activities];
    if (newIndex > oldIndex) newIndex -= 1;
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    final updated = [for (var i = 0; i < items.length; i++) items[i].copyWith(position: i)];
    _activities = [..._activities.where((a) => a.dayNumber != dayNumber), ...updated];
    notifyListeners();
    await repository.reorderActivities(_itinerary!.id, updated);
    await load();
  }

  Future<void> moveToDay(ItineraryActivity a, int dayNumber) async {
    if (a.dayNumber == dayNumber) return;
    final position = await repository.nextPosition(a.itineraryId, dayNumber);
    await repository.reorderActivities(a.itineraryId, [a.copyWith(dayNumber: dayNumber, position: position)]);
    await load();
  }

  Future<void> saveExpense(Expense e, {required bool isNew}) async {
    try {
      if (isNew) {
        await repository.addExpense(e);
      } else {
        await repository.updateExpense(e);
      }
    } finally {
      await load();
    }
  }

  Future<void> deleteExpense(Expense e) async {
    _expenses = _expenses.where((x) => x.id != e.id).toList();
    notifyListeners();
    await repository.deleteExpense(e);
    await load();
  }

  void _onSync() {
    if (sync.dataRevision == _seenRevision) return;
    _seenRevision = sync.dataRevision;
    load();
  }

  @override
  void dispose() {
    sync.removeListener(_onSync);
    super.dispose();
  }
}
