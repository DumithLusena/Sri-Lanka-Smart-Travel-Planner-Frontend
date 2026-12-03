import 'package:flutter/foundation.dart';
import '../core/network/api_exception.dart';
import '../core/utils/uuid.dart';
import '../data/models/ai_plan.dart';
import '../data/models/itinerary.dart';
import '../data/models/trip.dart';
import '../data/repositories/ai_repository.dart';
import '../data/repositories/trip_repository.dart';

enum PlannerStatus { idle, generating, ready, error }

class AiPlannerProvider extends ChangeNotifier {
  AiPlannerProvider({required this.aiRepository, required this.tripRepository});

  final AiRepository aiRepository;
  final TripRepository tripRepository;

  PlannerStatus _status = PlannerStatus.idle;
  AiPlanResult? _result;
  AiPlanRequest? _request;
  ApiException? _error;

  PlannerStatus get status => _status;
  AiPlanResult? get result => _result;
  AiPlanRequest? get request => _request;
  ApiException? get error => _error;
  bool get canOfferTemplate => _error?.templateFallbackAvailable ?? false;

  Future<void> generate(AiPlanRequest request) async {
    _request = request;
    _status = PlannerStatus.generating;
    _error = null;
    notifyListeners();
    try {
      _result = await aiRepository.generate(request);
      _status = PlannerStatus.ready;
    } on ApiException catch (e) {
      _error = e;
      _status = PlannerStatus.error;
    } catch (e) {
      _error = ApiException(message: 'Could not generate an itinerary: $e');
      _status = PlannerStatus.error;
    }
    notifyListeners();
  }

  Future<void> generateTemplate() async {
    final r = _request;
    if (r != null) await generate(r.withTemplateFallback());
  }

  void reset() {
    _status = PlannerStatus.idle;
    _result = null;
    _error = null;
    notifyListeners();
  }

  Future<String> saveToTrip({Trip? existing, String? newTripTitle}) async {
    final result = _result!;
    final req = _request!;
    final trip = existing ??
        await tripRepository.createTrip(Trip(
          id: Uuid.v4(),
          title: (newTripTitle == null || newTripTitle.trim().isEmpty) ? result.plan.title : newTripTitle.trim(),
          description: result.plan.summary,
          startLocation: req.startLocation,
          startDate: req.startDate,
          endDate: req.endDate,
          travellers: req.travellers,
          budget: req.budget,
          destinationIds: result.plan.destinationIds,
        ));
    final itinerary = Itinerary(
      id: Uuid.v4(),
      tripId: trip.id,
      title: result.plan.title,
      summary: result.plan.summary,
      source: result.source,
      aiModel: result.model,
      disclaimer: result.plan.disclaimer,
    );
    await tripRepository.saveItinerary(itinerary, result.toActivities(itinerary.id));
    if (existing != null && result.plan.destinationIds.isNotEmpty) {
      final merged = {...existing.destinationIds, ...result.plan.destinationIds}.toList();
      if (merged.length != existing.destinationIds.length) {
        final fresh = await tripRepository.trip(existing.id) ?? existing;
        await tripRepository.updateTrip(fresh.copyWith(destinationIds: merged));
      }
    }
    return trip.id;
  }
}
