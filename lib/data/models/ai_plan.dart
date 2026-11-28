import '../../core/utils/formatters.dart';
import '../../core/utils/uuid.dart';
import 'itinerary.dart';
import 'json_utils.dart';

const List<String> kTravelInterests = [
  'culture', 'history', 'beaches', 'wildlife', 'hiking', 'nature', 'food',
  'adventure', 'relaxation', 'photography', 'religion', 'shopping', 'tea',
];

const List<String> kTravelStyles = ['budget', 'comfort', 'luxury', 'adventure', 'family', 'relaxed'];

String titleCase(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class AiPlanRequest {
  const AiPlanRequest({
    required this.startLocation,
    required this.startDate,
    required this.endDate,
    required this.travellers,
    required this.budget,
    required this.interests,
    required this.travelStyle,
    this.preferredRegion,
    this.destinationIds = const [],
    this.notes,
    this.allowTemplateFallback = false,
  });

  final String startLocation;
  final String? preferredRegion;
  final List<int> destinationIds;
  final DateTime startDate;
  final DateTime endDate;
  final int travellers;
  final double budget;
  final List<String> interests;
  final String travelStyle;
  final String? notes;
  final bool allowTemplateFallback;

  int get days => Formatters.daysInclusive(startDate, endDate);

  AiPlanRequest withTemplateFallback() => AiPlanRequest(
        startLocation: startLocation,
        preferredRegion: preferredRegion,
        destinationIds: destinationIds,
        startDate: startDate,
        endDate: endDate,
        travellers: travellers,
        budget: budget,
        interests: interests,
        travelStyle: travelStyle,
        notes: notes,
        allowTemplateFallback: true,
      );

  Map<String, dynamic> toJson() => {
        'startLocation': startLocation,
        if (preferredRegion != null && preferredRegion!.isNotEmpty) 'preferredRegion': preferredRegion,
        'destinationIds': destinationIds,
        'startDate': Formatters.isoDate(startDate),
        'endDate': Formatters.isoDate(endDate),
        'travellers': travellers,
        'budget': budget,
        'interests': interests,
        'travelStyle': travelStyle,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        'allowTemplateFallback': allowTemplateFallback,
      };
}

class AiPlanActivity {
  const AiPlanActivity({
    required this.position,
    required this.title,
    this.description,
    this.startTime,
    this.endTime,
    this.locationName,
    this.destinationId,
    this.activityType = ActivityType.activity,
    this.estimatedCost = 0,
  });

  final int position;
  final String title;
  final String? description;
  final String? startTime;
  final String? endTime;
  final String? locationName;
  final int? destinationId;
  final ActivityType activityType;
  final double estimatedCost;

  factory AiPlanActivity.fromJson(Map<String, dynamic> json) => AiPlanActivity(
        position: asInt(json['position']),
        title: json['title']?.toString() ?? '',
        description: asStringOrNull(json['description']),
        startTime: asStringOrNull(json['startTime']),
        endTime: asStringOrNull(json['endTime']),
        locationName: asStringOrNull(json['locationName']),
        destinationId: asIntOrNull(json['destinationId']),
        activityType: ActivityTypeX.parse(json['activityType']?.toString()),
        estimatedCost: asDouble(json['estimatedCost']),
  );
}

class AiPlanDay {
  const AiPlanDay({
    required this.dayNumber,
    required this.theme,
    required this.activities,
    this.date,
    this.baseLocation,
    this.destinationId,
    this.estimatedCost = 0,
  });

  final int dayNumber;
  final DateTime? date;
  final String theme;
  final String? baseLocation;
  final int? destinationId;
  final List<AiPlanActivity> activities;
  final double estimatedCost;

  factory AiPlanDay.fromJson(Map<String, dynamic> json) => AiPlanDay(
        dayNumber: asInt(json['dayNumber'], 1),
        date: Formatters.parseIsoDate(json['date']?.toString()),
        theme: json['theme']?.toString() ?? '',
        baseLocation: asStringOrNull(json['baseLocation']),
        destinationId: asIntOrNull(json['destinationId']),
        activities: (json['activities'] as List? ?? const [])
            .map((a) => AiPlanActivity.fromJson(asMap(a)))
            .toList(),
        estimatedCost: asDouble(json['estimatedCost']),
  );
}

class AiPlan {
  const AiPlan({
    required this.title,
    required this.days,
    required this.disclaimer,
    this.summary,
    this.estimatedTotalCost = 0,
    this.currency = 'LKR',
    this.budgetNotes,
    this.travelTips = const [],
    this.uncertainNotes = const [],
    this.destinationIds = const [],
    this.warnings = const [],
    this.verified = false,
  });

  final String title;
  final String? summary;
  final List<AiPlanDay> days;
  final double estimatedTotalCost;
  final String currency;
  final String? budgetNotes;
  final List<String> travelTips;
  final List<String> uncertainNotes;
  final List<int> destinationIds;
  final String disclaimer;
  final List<String> warnings;
  final bool verified;

  int get activityCount => days.fold(0, (sum, d) => sum + d.activities.length);

  factory AiPlan.fromJson(Map<String, dynamic> json) => AiPlan(
        title: json['title']?.toString() ?? 'Your Sri Lanka itinerary',
        summary: asStringOrNull(json['summary']),
        days: (json['days'] as List? ?? const []).map((d) => AiPlanDay.fromJson(asMap(d))).toList(),
        estimatedTotalCost: asDouble(json['estimatedTotalCost']),
        currency: json['currency']?.toString() ?? 'LKR',
        budgetNotes: asStringOrNull(json['budgetNotes']),
        travelTips: asStringList(json['travelTips']),
        uncertainNotes: asStringList(json['uncertainNotes']),
        destinationIds: asIntList(json['destinationIds']),
        disclaimer: json['disclaimer']?.toString() ??
            'Suggestions are estimates and have not been verified. Check details with official sources.',
        warnings: asStringList(json['warnings']),
        verified: asBool(json['verified']),
      );
}

class AiPlanResult {
  const AiPlanResult({
    required this.source,
    required this.plan,
    required this.generatedAt,
    this.model,
    this.fallbackReason,
  });

  final ItinerarySource source;
  final AiPlan plan;
  final String? model;
  final DateTime generatedAt;
  final String? fallbackReason;

  bool get isAi => source == ItinerarySource.ai;

  factory AiPlanResult.fromJson(Map<String, dynamic> json) => AiPlanResult(
        source: ItinerarySourceX.parse(json['source']?.toString()),
        model: asStringOrNull(json['model']),
        generatedAt: asDateTimeOrNull(json['generatedAt']) ?? DateTime.now(),
        fallbackReason: asStringOrNull(json['fallbackReason']),
        plan: AiPlan.fromJson(asMap(json['plan'])),
      );

  List<ItineraryActivity> toActivities(String itineraryId) => [
        for (final day in plan.days)
          for (final a in day.activities)
            ItineraryActivity(
              id: Uuid.v4(),
              itineraryId: itineraryId,
              dayNumber: day.dayNumber,
              position: a.position,
              title: a.title.length > 150 ? a.title.substring(0, 150) : a.title,
              description: a.description,
              startTime: a.startTime,
              endTime: a.endTime,
              locationName: a.locationName,
              destinationId: a.destinationId,
              estimatedCost: a.estimatedCost,
              activityType: a.activityType,
            ),
      ];
}
