import 'json_utils.dart';

enum ActivityType { sightseeing, food, transport, accommodation, activity, rest, other }

extension ActivityTypeX on ActivityType {
  String get apiName => name;

  String get label => switch (this) {
        ActivityType.sightseeing => 'Sightseeing',
        ActivityType.food => 'Food & dining',
        ActivityType.transport => 'Transport',
        ActivityType.accommodation => 'Accommodation',
        ActivityType.activity => 'Activity',
        ActivityType.rest => 'Rest',
        ActivityType.other => 'Other',
      };

  static ActivityType parse(String? value) =>
      ActivityType.values.firstWhere((t) => t.name == value, orElse: () => ActivityType.activity);
}

enum ItinerarySource { ai, manual, template }

extension ItinerarySourceX on ItinerarySource {
  String get label => switch (this) {
        ItinerarySource.ai => 'AI generated',
        ItinerarySource.manual => 'Created by you',
        ItinerarySource.template => 'Basic plan',
      };

  static ItinerarySource parse(String? value) =>
      ItinerarySource.values.firstWhere((s) => s.name == value, orElse: () => ItinerarySource.manual);
}

class Itinerary {
  const Itinerary({
    required this.id,
    required this.tripId,
    required this.title,
    this.summary,
    this.source = ItinerarySource.manual,
    this.aiModel,
    this.disclaimer,
    this.version = 0,
    this.updatedAt,
  });

  final String id;
  final String tripId;
  final String title;
  final String? summary;
  final ItinerarySource source;
  final String? aiModel;
  final String? disclaimer;
  final int version;
  final DateTime? updatedAt;

  Itinerary copyWith({String? title, String? summary, int? version}) => Itinerary(
        id: id,
        tripId: tripId,
        title: title ?? this.title,
        summary: summary ?? this.summary,
        source: source,
        aiModel: aiModel,
        disclaimer: disclaimer,
        version: version ?? this.version,
        updatedAt: DateTime.now(),
      );

  factory Itinerary.fromJson(Map<String, dynamic> json) => Itinerary(
        id: json['id'].toString(),
        tripId: json['tripId'].toString(),
        title: json['title']?.toString() ?? '',
        summary: asStringOrNull(json['summary']),
        source: ItinerarySourceX.parse(json['source']?.toString()),
        aiModel: asStringOrNull(json['aiModel']),
        disclaimer: asStringOrNull(json['disclaimer']),
        version: asInt(json['version']),
        updatedAt: asDateTimeOrNull(json['updatedAt']),
  );

  Map<String, Object?> toDb() => {
        'id': id,
        'trip_id': tripId,
        'title': title,
        'summary': summary,
        'source': source.name,
        'ai_model': aiModel,
        'disclaimer': disclaimer,
        'version': version,
        'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
  };

  factory Itinerary.fromDb(Map<String, Object?> row) => Itinerary(
        id: row['id'] as String,
        tripId: row['trip_id'] as String,
        title: row['title'] as String,
        summary: row['summary'] as String?,
        source: ItinerarySourceX.parse(row['source'] as String?),
        aiModel: row['ai_model'] as String?,
        disclaimer: row['disclaimer'] as String?,
        version: asInt(row['version']),
        updatedAt: asDateTimeOrNull(row['updated_at']),
  );
}

class ItineraryActivity {
  const ItineraryActivity({
    required this.id,
    required this.itineraryId,
    required this.dayNumber,
    required this.position,
    required this.title,
    this.description,
    this.startTime,
    this.endTime,
    this.locationName,
    this.destinationId,
    this.estimatedCost = 0,
    this.activityType = ActivityType.activity,
    this.isCompleted = false,
    this.version = 0,
  });

  final String id;
  final String itineraryId;
  final int dayNumber;
  final int position;
  final String title;
  final String? description;

  final String? startTime;
  final String? endTime;
  final String? locationName;
  final int? destinationId;
  final double estimatedCost;
  final ActivityType activityType;
  final bool isCompleted;
  final int version;

  ItineraryActivity copyWith({
    int? dayNumber,
    int? position,
    String? title,
    String? description,
    String? startTime,
    String? endTime,
    String? locationName,
    int? destinationId,
    double? estimatedCost,
    ActivityType? activityType,
    bool? isCompleted,
    int? version,
    bool clearTimes = false,
  }) =>
      ItineraryActivity(
        id: id,
        itineraryId: itineraryId,
        dayNumber: dayNumber ?? this.dayNumber,
        position: position ?? this.position,
        title: title ?? this.title,
        description: description ?? this.description,
        startTime: clearTimes ? startTime : (startTime ?? this.startTime),
        endTime: clearTimes ? endTime : (endTime ?? this.endTime),
        locationName: locationName ?? this.locationName,
        destinationId: destinationId ?? this.destinationId,
        estimatedCost: estimatedCost ?? this.estimatedCost,
        activityType: activityType ?? this.activityType,
        isCompleted: isCompleted ?? this.isCompleted,
        version: version ?? this.version,
      );

  Map<String, dynamic> toApiJson() => {
        'dayNumber': dayNumber,
        'position': position,
        'title': title,
        'description': description,
        'startTime': startTime,
        'endTime': endTime,
        'locationName': locationName,
        'destinationId': destinationId,
        'estimatedCost': estimatedCost,
        'activityType': activityType.apiName,
        'isCompleted': isCompleted,
      };

  factory ItineraryActivity.fromJson(Map<String, dynamic> json) => ItineraryActivity(
        id: json['id'].toString(),
        itineraryId: json['itineraryId'].toString(),
        dayNumber: asInt(json['dayNumber'], 1),
        position: asInt(json['position']),
        title: json['title']?.toString() ?? '',
        description: asStringOrNull(json['description']),
        startTime: asStringOrNull(json['startTime']),
        endTime: asStringOrNull(json['endTime']),
        locationName: asStringOrNull(json['locationName']),
        destinationId: asIntOrNull(json['destinationId']),
        estimatedCost: asDouble(json['estimatedCost']),
        activityType: ActivityTypeX.parse(json['activityType']?.toString()),
        isCompleted: asBool(json['isCompleted']),
        version: asInt(json['version']),
  );

  Map<String, Object?> toDb() => {
        'id': id,
        'itinerary_id': itineraryId,
        'day_number': dayNumber,
        'position': position,
        'title': title,
        'description': description,
        'start_time': startTime,
        'end_time': endTime,
        'location_name': locationName,
        'destination_id': destinationId,
        'estimated_cost': estimatedCost,
        'activity_type': activityType.apiName,
        'is_completed': isCompleted ? 1 : 0,
        'version': version,
  };

  factory ItineraryActivity.fromDb(Map<String, Object?> row) => ItineraryActivity(
        id: row['id'] as String,
        itineraryId: row['itinerary_id'] as String,
        dayNumber: asInt(row['day_number'], 1),
        position: asInt(row['position']),
        title: row['title'] as String,
        description: row['description'] as String?,
        startTime: row['start_time'] as String?,
        endTime: row['end_time'] as String?,
        locationName: row['location_name'] as String?,
        destinationId: asIntOrNull(row['destination_id']),
        estimatedCost: asDouble(row['estimated_cost']),
        activityType: ActivityTypeX.parse(row['activity_type'] as String?),
        isCompleted: asBool(row['is_completed']),
        version: asInt(row['version']),
  );
}

class ItineraryDay {
  const ItineraryDay({required this.dayNumber, required this.date, required this.activities});

  final int dayNumber;
  final DateTime? date;
  final List<ItineraryActivity> activities;

  double get estimatedCost => activities.fold(0, (sum, a) => sum + a.estimatedCost);

  static List<ItineraryDay> group(List<ItineraryActivity> activities, {required int dayCount, DateTime? startDate}) {
    final maxDay = activities.fold<int>(dayCount, (m, a) => a.dayNumber > m ? a.dayNumber : m);
    return List.generate(maxDay, (i) {
      final day = i + 1;
      final items = activities.where((a) => a.dayNumber == day).toList()
        ..sort((a, b) {
          final byPos = a.position.compareTo(b.position);
          if (byPos != 0) return byPos;
          return (a.startTime ?? '').compareTo(b.startTime ?? '');
        });
      return ItineraryDay(
        dayNumber: day,
        date: startDate?.add(Duration(days: i)),
        activities: items,
      );
    });
  }
}
