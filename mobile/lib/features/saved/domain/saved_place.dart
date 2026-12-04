class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.label,
    required this.lat,
    required this.lng,
    this.areaId,
    this.address,
    this.distanceKm,
  });

  final int id;
  final String label;
  final double lat;
  final double lng;
  final int? areaId;

  /// Street line shown under the label when the API knows one (`address`).
  final String? address;

  /// Distance from the user when the API returns one (`distance_km`).
  final double? distanceKm;

  factory SavedPlace.fromJson(Map<String, dynamic> json) {
    return SavedPlace(
      id: json['id'] as int,
      label: json['label'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      areaId: (json['area_id'] as num?)?.toInt(),
      address: json['address'] as String?,
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }
}
