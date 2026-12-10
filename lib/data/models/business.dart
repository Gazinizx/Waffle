class Business {
  const Business({
    required this.id,
    required this.name,
    this.description,
    this.logoUrl,
    this.coverUrl,
    this.city,
    this.district,
    required this.pickupEnabled,
    required this.deliveryEnabled,
    required this.estimatedPrepMinutes,
    this.averageRating = 0,
    this.ratingCount = 0,
  });

  final String id;
  final String name;
  final String? description;
  final String? logoUrl;
  final String? coverUrl;
  final String? city;
  final String? district;
  final bool pickupEnabled;
  final bool deliveryEnabled;
  final int estimatedPrepMinutes;
  final double averageRating;
  final int ratingCount;

  factory Business.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['business_rating_summary'];
    final summary = rawSummary is List
        ? (rawSummary.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(rawSummary.first))
        : rawSummary is Map
            ? Map<String, dynamic>.from(rawSummary)
            : <String, dynamic>{};
    return Business(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        logoUrl: json['logo_url'] as String?,
        coverUrl: json['cover_url'] as String?,
        city: json['city'] as String?,
        district: json['district'] as String?,
        pickupEnabled: json['pickup_enabled'] as bool? ?? true,
        deliveryEnabled: json['delivery_enabled'] as bool? ?? false,
        estimatedPrepMinutes: json['estimated_prep_minutes'] as int? ?? 20,
        averageRating: (summary['average_rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (summary['rating_count'] as num?)?.toInt() ?? 0,
      );
  }
}
