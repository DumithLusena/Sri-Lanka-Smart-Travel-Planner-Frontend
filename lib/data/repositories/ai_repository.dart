import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../models/ai_plan.dart';
import '../remote/remote_apis.dart';

class AiRepository {
  AiRepository({required this.api, required this.connectivity});

  final AiApi api;
  final ConnectivityService connectivity;

  Future<AiPlanResult> generate(AiPlanRequest request) async {
    if (!connectivity.isOnline && !await connectivity.probe()) {
      throw const ApiException(
        message: 'AI planning needs an internet connection. Your saved trips and itineraries remain available offline.',
        code: 'OFFLINE',
        isNetworkError: true,
      );
    }
    return api.generate(request);
  }
}
