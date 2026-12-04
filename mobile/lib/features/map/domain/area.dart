class Area {
  const Area({
    required this.id,
    required this.code,
    required this.name,
    required this.region,
    required this.lat,
    required this.lng,
    this.nameEn,
    this.nameAr,
    this.collisions,
    this.ksiRate,
    this.worstCell,
    this.worstRiskIndex,
    this.distanceKm,
  });

  final int id;
  final String code;
  final String name;
  final String region;
  final double lat;
  final double lng;
  final String? nameEn;
  final String? nameAr;
  final int? collisions;
  final double? ksiRate;
  final String? worstCell;
  final double? worstRiskIndex;

  /// Distance from the user when the API returns one (`distance_km`); search rows show it
  /// as their second line, the way the mockup does.
  final double? distanceKm;

  factory Area.fromJson(Map<String, dynamic> json) {
    final stats = (json['stats'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Area(
      id: json['id'] as int,
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? json['name_en'] as String? ?? '',
      region: json['region'] as String? ?? json['region_en'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      nameEn: json['name_en'] as String?,
      nameAr: json['name_ar'] as String?,
      collisions: (stats['collisions'] as num?)?.toInt(),
      ksiRate: (stats['ksi_rate'] as num?)?.toDouble(),
      worstCell: stats['worst_cell'] as String?,
      worstRiskIndex: (stats['worst_risk_index'] as num?)?.toDouble(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'region': region,
        'lat': lat,
        'lng': lng,
        'name_en': nameEn,
        'name_ar': nameAr,
        'collisions': collisions,
        'ksi_rate': ksiRate,
        'worst_cell': worstCell,
        'worst_risk_index': worstRiskIndex,
        'distance_km': distanceKm,
      };
}

class AreaComparison {
  const AreaComparison({
    required this.a,
    required this.b,
    required this.safer,
    required this.difference,
  });

  final Area a;
  final Area b;
  final String safer;
  final double difference;

  factory AreaComparison.fromJson(Map<String, dynamic> json) {
    final verdict =
        (json['verdict'] as Map?)?.cast<String, dynamic>() ?? const {};
    return AreaComparison(
      a: Area.fromJson((json['a'] as Map).cast<String, dynamic>()),
      b: Area.fromJson((json['b'] as Map).cast<String, dynamic>()),
      safer: verdict['safer'] as String? ?? 'similar',
      difference: (verdict['difference'] as num?)?.toDouble() ?? 0,
    );
  }
}
