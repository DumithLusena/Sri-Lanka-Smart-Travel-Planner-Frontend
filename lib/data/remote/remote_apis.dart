import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../models/ai_plan.dart';
import '../models/destination.dart';
import '../models/expense.dart';
import '../models/itinerary.dart';
import '../models/sync_models.dart';
import '../models/trip.dart';
import '../models/user.dart';

class AuthSession {
  const AuthSession({required this.token, required this.user});
  final String token;
  final AppUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    token: json['token'].toString(),
    user: AppUser.fromJson((json['user'] as Map).cast<String, dynamic>()),
  );
}

class AuthApi {
  AuthApi(this._c);
  final ApiClient _c;

  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String? avatarPath,
  }) async {
    final fields = {'fullName': fullName, 'email': email, 'phone': phone, 'password': password};
    final response = avatarPath == null
        ? await _c.post('/register', auth: false, body: fields)
        : await _c.postMultipart(
            '/register',
            auth: false,
            fields: fields,
            fileField: 'avatar',
            filePath: avatarPath,
          );
    return AuthSession.fromJson(response.map);
  }

  Future<AuthSession> login({required String email, required String password}) async =>
      AuthSession.fromJson((await _c.post('/login', auth: false, body: {'email': email, 'password': password})).map);

  Future<void> forgotPassword(String email) =>
      _c.post('/forgot-password', auth: false, body: {'email': email});

  Future<String> verifyResetCode({required String email, required String code}) async =>
      (await _c.post('/verify-reset-code', auth: false, body: {'email': email, 'code': code})).map['resetToken'].toString();

  Future<void> resetPassword({required String resetToken, required String newPassword}) =>
      _c.post('/reset-password', auth: false, body: {'resetToken': resetToken, 'newPassword': newPassword});

  Future<AppUser> me() async => AppUser.fromJson((await _c.get('/users/me')).map);

  Future<AppUser> updateProfile(Map<String, dynamic> fields) async =>
      AppUser.fromJson((await _c.put('/users/me', body: fields)).map);

  Future<AppUser> uploadAvatar(String filePath) async => AppUser.fromJson(
        (await _c.postMultipart(
          '/users/me/avatar',
          fields: const {},
          fileField: 'avatar',
          filePath: filePath,
        ))
            .map,
      );

  Future<AppUser> deleteAvatar() async =>
      AppUser.fromJson((await _c.delete('/users/me/avatar')).map);

  Future<void> deleteAccount() => _c.delete('/users/me');

  Future<void> changePassword({required String currentPassword, required String newPassword}) =>
      _c.put('/users/me/password', body: {'currentPassword': currentPassword, 'newPassword': newPassword});
}

class DestinationApi {
  DestinationApi(this._c);
  final ApiClient _c;

  Future<List<Destination>> all() async {
    final res = await _c.get('/destinations', query: {'limit': '100', 'sort': 'popular'});
    return res.list.map(Destination.fromJson).toList();
  }

  Future<Destination> get(int id) async => Destination.fromJson((await _c.get('/destinations/$id')).map);

  Future<List<DestinationCategory>> categories() async =>
      (await _c.get('/categories', auth: false)).list.map(DestinationCategory.fromJson).toList();

  Future<void> save(int destinationId) => _c.put('/saved/$destinationId');

  Future<void> unsave(int destinationId) => _c.delete('/saved/$destinationId');
}

class TripApi {
  TripApi(this._c);
  final ApiClient _c;

  Future<Trip> create(Trip trip) async =>
      Trip.fromJson((await _c.post('/trips', body: {'id': trip.id, ...trip.toApiJson()})).map);

  Future<Trip> update(Trip trip, {required int baseVersion}) async => Trip.fromJson(
      (await _c.put('/trips/${trip.id}', body: {...trip.toApiJson(), if (baseVersion > 0) 'version': baseVersion})).map);

  Future<void> delete(String id, {required int baseVersion}) =>
      _c.delete('/trips/$id', query: baseVersion > 0 ? {'version': '$baseVersion'} : null);

  Future<Itinerary> saveItinerary(Itinerary it, List<ItineraryActivity> activities) async {
    final res = await _c.post('/trips/${it.tripId}/itinerary', body: {
      'id': it.id,
      'title': it.title,
      'summary': it.summary,
      'source': it.source.name,
      'aiModel': it.aiModel,
      'disclaimer': it.disclaimer,
      'activities': [for (final a in activities) {'id': a.id, ...a.toApiJson()}],
    });
    return Itinerary.fromJson(res.map);
  }

  Future<Itinerary> updateItinerary(Itinerary it, {required int baseVersion}) async => Itinerary.fromJson((await _c.patch(
      '/itineraries/${it.id}',
      body: {'title': it.title, 'summary': it.summary, if (baseVersion > 0) 'version': baseVersion}))
      .map);

  Future<void> deleteItinerary(String id) => _c.delete('/itineraries/$id');

  Future<ItineraryActivity> addActivity(ItineraryActivity a) async => ItineraryActivity.fromJson(
      (await _c.post('/itineraries/${a.itineraryId}/activities', body: {'id': a.id, ...a.toApiJson()})).map);

  Future<ItineraryActivity> updateActivity(ItineraryActivity a, {required int baseVersion}) async =>
      ItineraryActivity.fromJson((await _c.put('/activities/${a.id}',
          body: {...a.toApiJson(), if (baseVersion > 0) 'version': baseVersion}))
          .map);

  Future<void> deleteActivity(String id, {required int baseVersion}) =>
      _c.delete('/activities/$id', query: baseVersion > 0 ? {'version': '$baseVersion'} : null);

  Future<List<ItineraryActivity>> reorder(String itineraryId, List<ItineraryActivity> ordered) async {
    final res = await _c.patch('/itineraries/$itineraryId/activities/reorder', body: {
      'items': [for (final a in ordered) {'id': a.id, 'dayNumber': a.dayNumber, 'position': a.position}],
    });
    return (res.map['activities'] as List)
        .map((e) => ItineraryActivity.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<Expense> addExpense(Expense e) async =>
      Expense.fromJson((await _c.post('/trips/${e.tripId}/expenses', body: {'id': e.id, ...e.toApiJson()})).map);

  Future<Expense> updateExpense(Expense e, {required int baseVersion}) async => Expense.fromJson(
      (await _c.put('/expenses/${e.id}', body: {...e.toApiJson(), if (baseVersion > 0) 'version': baseVersion})).map);

  Future<void> deleteExpense(String id, {required int baseVersion}) =>
      _c.delete('/expenses/$id', query: baseVersion > 0 ? {'version': '$baseVersion'} : null);
}

class AiApi {
  AiApi(this._c);
  final ApiClient _c;

  Future<bool> isConfigured() async => (await _c.get('/ai/status')).map['configured'] == true;

  Future<AiPlanResult> generate(AiPlanRequest request) async => AiPlanResult.fromJson(
      (await _c.post('/ai/itinerary', body: request.toJson(), timeout: AppConfig.aiRequestTimeout)).map);
}

class PullResult {
  const PullResult({
    required this.serverTime,
    required this.full,
    required this.trips,
    required this.itineraries,
    required this.activities,
    required this.expenses,
    required this.savedDestinationIds,
  });

  final String serverTime;
  final bool full;
  final List<Map<String, dynamic>> trips;
  final List<Map<String, dynamic>> itineraries;
  final List<Map<String, dynamic>> activities;
  final List<Map<String, dynamic>> expenses;
  final List<int> savedDestinationIds;
}

class SyncApi {
  SyncApi(this._c);
  final ApiClient _c;

  Future<List<SyncResult>> push(List<SyncOperation> ops) async {
    final res = await _c.post('/sync/push', body: {'operations': ops.map((o) => o.toPushJson()).toList()});
    return (res.map['results'] as List).map((r) => SyncResult.fromJson((r as Map).cast<String, dynamic>())).toList();
  }

  Future<PullResult> pull({String? since}) async {
    final res = await _c.get('/sync/pull', query: since == null ? null : {'since': since});
    final m = res.map;
    List<Map<String, dynamic>> list(String key) =>
        (m[key] as List? ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    return PullResult(
      serverTime: m['serverTime'].toString(),
      full: m['full'] == true,
      trips: list('trips'),
      itineraries: list('itineraries'),
      activities: list('activities'),
      expenses: list('expenses'),
      savedDestinationIds: (m['savedDestinationIds'] as List? ?? const []).map((e) => (e as num).toInt()).toList(),
    );
  }
}
