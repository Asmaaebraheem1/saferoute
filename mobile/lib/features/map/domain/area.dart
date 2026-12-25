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
    this.nightCollisions,
    this.nightKsiRate,
    this.rainCollisions,
    this.rainKsiRate,
    this.dangerousCells,
    this.mode,
    this.modeCollisions,
    this.modeKsiRate,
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

  /// Collisions in the dark (`light_conditions != daylight`) and how many were KSI.
  final int? nightCollisions;
  final double? nightKsiRate;

  /// Collisions in rain/snow/fog or on a wet/snowy/flooded surface, and their KSI rate.
  final int? rainCollisions;
  final double? rainKsiRate;

  /// Hotspot cells in the area above the caution threshold.
  final int? dangerousCells;

  /// Travel mode the `/areas/compare?mode=` stats were computed for, and the
  /// collisions that injured someone travelling that way.
  final String? mode;
  final int? modeCollisions;
  final double? modeKsiRate;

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
      nightCollisions: (stats['night_collisions'] as num?)?.toInt(),
      nightKsiRate: (stats['night_ksi_rate'] as num?)?.toDouble(),
      rainCollisions: (stats['rain_collisions'] as num?)?.toInt(),
      rainKsiRate: (stats['rain_ksi_rate'] as num?)?.toDouble(),
      dangerousCells: (stats['dangerous_cells'] as num?)?.toInt(),
      mode: stats['mode'] as String?,
      modeCollisions: (stats['mode_collisions'] as num?)?.toInt(),
      modeKsiRate: (stats['mode_ksi_rate'] as num?)?.toDouble(),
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
        'night_collisions': nightCollisions,
        'night_ksi_rate': nightKsiRate,
        'rain_collisions': rainCollisions,
        'rain_ksi_rate': rainKsiRate,
        'dangerous_cells': dangerousCells,
        'mode': mode,
        'mode_collisions': modeCollisions,
        'mode_ksi_rate': modeKsiRate,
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
    this.basis,
    this.mode,
  });

  final Area a;
  final Area b;
  final String safer;
  final double difference;

  /// Which rate the verdict was computed on (`ksi_rate` or `mode_ksi_rate`).
  final String? basis;
  final String? mode;

  factory AreaComparison.fromJson(Map<String, dynamic> json) {
    final verdict =
        (json['verdict'] as Map?)?.cast<String, dynamic>() ?? const {};
    return AreaComparison(
      a: Area.fromJson((json['a'] as Map).cast<String, dynamic>()),
      b: Area.fromJson((json['b'] as Map).cast<String, dynamic>()),
      safer: verdict['safer'] as String? ?? 'similar',
      difference: (verdict['difference'] as num?)?.toDouble() ?? 0,
      basis: verdict['basis'] as String?,
      mode: verdict['mode'] as String?,
    );
  }
}
