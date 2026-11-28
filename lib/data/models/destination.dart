import 'json_utils.dart';

class DestinationCategory {
  const DestinationCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.icon,
    this.description,
    this.destinationCount = 0,
  });

  final int id;
  final String name;
  final String slug;
  final String icon;
  final String? description;
  final int destinationCount;

  factory DestinationCategory.fromJson(Map<String, dynamic> json) => DestinationCategory(
        id: asInt(json['id']),
        name: json['name']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        icon: json['icon']?.toString() ?? 'place',
        description: asStringOrNull(json['description']),
        destinationCount: asInt(json['destinationCount']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'icon': icon,
        'description': description,
        'destinationCount': destinationCount,
  };
}

class Destination {
  const Destination({
    required this.id,
    required this.name,
    required this.slug,
    required this.province,
    required this.district,
    required this.shortDescription,
    required this.description,
    required this.highlights,
    required this.bestTimeToVisit,
    required this.recommendedDurationDays,
    required this.avgDailyCostLkr,
    required this.latitude,
    required this.longitude,
    required this.rating,
    required this.isFeatured,
    required this.popularityScore,
    required this.category,
    this.imageUrl,
    this.imageAttribution,
    this.travelTips,
  });

  final int id;
  final String name;
  final String slug;
  final String province;
  final String district;
  final String shortDescription;
  final String description;
  final List<String> highlights;
  final String bestTimeToVisit;
  final int recommendedDurationDays;
  final double avgDailyCostLkr;
  final double latitude;
  final double longitude;
  final double rating;
  final bool isFeatured;
  final int popularityScore;
  final DestinationCategory category;
  final String? imageUrl;
  final String? imageAttribution;
  final String? travelTips;

  String get locationLabel => '$district, $province';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) ||
        province.toLowerCase().contains(q) ||
        district.toLowerCase().contains(q) ||
        shortDescription.toLowerCase().contains(q) ||
        category.name.toLowerCase().contains(q) ||
        highlights.any((h) => h.toLowerCase().contains(q));
  }

  factory Destination.fromJson(Map<String, dynamic> json) => Destination(
        id: asInt(json['id']),
        name: json['name']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        province: json['province']?.toString() ?? '',
        district: json['district']?.toString() ?? '',
        shortDescription: json['shortDescription']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        highlights: asStringList(json['highlights']),
        bestTimeToVisit: json['bestTimeToVisit']?.toString() ?? '',
        recommendedDurationDays: asInt(json['recommendedDurationDays'], 1),
        avgDailyCostLkr: asDouble(json['avgDailyCostLkr']),
        latitude: asDouble(json['latitude']),
        longitude: asDouble(json['longitude']),
        rating: asDouble(json['rating']),
        isFeatured: asBool(json['isFeatured']),
        popularityScore: asInt(json['popularityScore']),
        category: DestinationCategory.fromJson(asMap(json['category'])),
        imageUrl: asStringOrNull(json['imageUrl']),
        imageAttribution: asStringOrNull(json['imageAttribution']),
        travelTips: asStringOrNull(json['travelTips']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'province': province,
        'district': district,
        'shortDescription': shortDescription,
        'description': description,
        'highlights': highlights,
        'bestTimeToVisit': bestTimeToVisit,
        'recommendedDurationDays': recommendedDurationDays,
        'avgDailyCostLkr': avgDailyCostLkr,
        'latitude': latitude,
        'longitude': longitude,
        'rating': rating,
        'isFeatured': isFeatured,
        'popularityScore': popularityScore,
        'category': category.toJson(),
        'imageUrl': imageUrl,
        'imageAttribution': imageAttribution,
        'travelTips': travelTips,
  };
}
