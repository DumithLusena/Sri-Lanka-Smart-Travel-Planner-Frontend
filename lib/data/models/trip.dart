import 'dart:convert';
import '../../core/utils/formatters.dart';
import 'json_utils.dart';

enum TripStatus { upcoming, ongoing, completed }

extension TripStatusLabel on TripStatus {
  String get label => switch (this) {
        TripStatus.upcoming => 'Upcoming',
        TripStatus.ongoing => 'Ongoing',
        TripStatus.completed => 'Completed',
  };
}

class Trip {
  const Trip({
    required this.id,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.description,
    this.startLocation,
    this.travellers = 1,
    this.budget = 0,
    this.currency = 'LKR',
    this.destinationIds = const [],
    this.version = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String? description;
  final String? startLocation;
  final DateTime startDate;
  final DateTime endDate;
  final int travellers;
  final double budget;
  final String currency;
  final List<int> destinationIds;
  final int version;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get durationDays => Formatters.daysInclusive(startDate, endDate);

  bool get isSynced => version > 0;

  TripStatus statusOn(DateTime today) {
    final t = Formatters.dateOnly(today);
    if (t.isBefore(Formatters.dateOnly(startDate))) return TripStatus.upcoming;
    if (t.isAfter(Formatters.dateOnly(endDate))) return TripStatus.completed;
    return TripStatus.ongoing;
  }

  TripStatus get status => statusOn(DateTime.now());

  int daysUntilStart(DateTime today) {
    final diff = Formatters.daysInclusive(today, startDate) - 1;
    return diff > 0 ? diff : 0;
  }

  Trip copyWith({
    String? title,
    String? description,
    String? startLocation,
    DateTime? startDate,
    DateTime? endDate,
    int? travellers,
    double? budget,
    String? currency,
    List<int>? destinationIds,
    int? version,
    DateTime? updatedAt,
  }) =>
      Trip(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        startLocation: startLocation ?? this.startLocation,
        startDate: startDate ?? this.startDate,
        endDate: endDate ?? this.endDate,
        travellers: travellers ?? this.travellers,
        budget: budget ?? this.budget,
        currency: currency ?? this.currency,
        destinationIds: destinationIds ?? this.destinationIds,
        version: version ?? this.version,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toApiJson() => {
        'title': title,
        'description': description,
        'startLocation': startLocation,
        'startDate': Formatters.isoDate(startDate),
        'endDate': Formatters.isoDate(endDate),
        'travellers': travellers,
        'budget': budget,
        'currency': currency,
        'destinationIds': destinationIds,
  };

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
        id: json['id'].toString(),
        title: json['title']?.toString() ?? '',
        description: asStringOrNull(json['description']),
        startLocation: asStringOrNull(json['startLocation']),
        startDate: Formatters.parseIsoDate(json['startDate']?.toString()) ?? DateTime.now(),
        endDate: Formatters.parseIsoDate(json['endDate']?.toString()) ?? DateTime.now(),
        travellers: asInt(json['travellers'], 1),
        budget: asDouble(json['budget']),
        currency: json['currency']?.toString() ?? 'LKR',
        destinationIds: asIntList(json['destinationIds']),
        version: asInt(json['version']),
        createdAt: asDateTimeOrNull(json['createdAt']),
        updatedAt: asDateTimeOrNull(json['updatedAt']),
  );

  Map<String, Object?> toDb() => {
        'id': id,
        'title': title,
        'description': description,
        'start_location': startLocation,
        'start_date': Formatters.isoDate(startDate),
        'end_date': Formatters.isoDate(endDate),
        'travellers': travellers,
        'budget': budget,
        'currency': currency,
        'destination_ids': jsonEncode(destinationIds),
        'version': version,
        'created_at': (createdAt ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
  };

  factory Trip.fromDb(Map<String, Object?> row) => Trip(
        id: row['id'] as String,
        title: row['title'] as String,
        description: row['description'] as String?,
        startLocation: row['start_location'] as String?,
        startDate: Formatters.parseIsoDate(row['start_date'] as String?) ?? DateTime.now(),
        endDate: Formatters.parseIsoDate(row['end_date'] as String?) ?? DateTime.now(),
        travellers: asInt(row['travellers'], 1),
        budget: asDouble(row['budget']),
        currency: (row['currency'] as String?) ?? 'LKR',
        destinationIds: asIntList(row['destination_ids']),
        version: asInt(row['version']),
        createdAt: asDateTimeOrNull(row['created_at']),
        updatedAt: asDateTimeOrNull(row['updated_at']),
  );
}
