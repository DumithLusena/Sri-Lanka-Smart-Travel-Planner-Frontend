import 'json_utils.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.country,
    this.bio,
    this.avatarUrl,
    this.preferredCurrency = 'LKR',
    this.createdAt,
  });

  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final String? country;
  final String? bio;
  final String? avatarUrl;
  final String preferredCurrency;
  final DateTime? createdAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: asInt(json['id']),
        fullName: json['fullName']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        phone: asStringOrNull(json['phone']),
        country: asStringOrNull(json['country']),
        bio: asStringOrNull(json['bio']),
        avatarUrl: asStringOrNull(json['avatarUrl']),
        preferredCurrency: json['preferredCurrency']?.toString() ?? 'LKR',
        createdAt: asDateTimeOrNull(json['createdAt']),
  );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'country': country,
        'bio': bio,
        'avatarUrl': avatarUrl,
        'preferredCurrency': preferredCurrency,
        'createdAt': createdAt?.toIso8601String(),
  };
}
