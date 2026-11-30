class Business {
  const Business({
    required this.id,
    required this.name,
    this.description,
    this.logoUrl,
    this.city,
    this.district,
    required this.pickupEnabled,
    required this.deliveryEnabled,
    required this.estimatedPrepMinutes,
  });

  final String id;
  final String name;
  final String? description;
  final String? logoUrl;
  final String? city;
  final String? district;
  final bool pickupEnabled;
  final bool deliveryEnabled;
  final int estimatedPrepMinutes;

  factory Business.fromJson(Map<String, dynamic> json) => Business(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        logoUrl: json['logo_url'] as String?,
        city: json['city'] as String?,
        district: json['district'] as String?,
        pickupEnabled: json['pickup_enabled'] as bool? ?? true,
        deliveryEnabled: json['delivery_enabled'] as bool? ?? false,
        estimatedPrepMinutes: json['estimated_prep_minutes'] as int? ?? 20,
      );
}
