class HotspotCell {
  const HotspotCell({
    required this.cellId,
    required this.year,
    required this.lat,
    required this.lng,
    required this.riskIndex,
    required this.riskBand,
    required this.collisions,
    required this.ksi,
    this.topCondition,
    this.topHour,
    this.trendDelta,
    this.areaId,
  });

  final String cellId;
  final int year;
  final double lat;
  final double lng;
  final double riskIndex;
  final String riskBand;
  final int collisions;
  final int ksi;
  final String? topCondition;
  final int? topHour;
  final double? trendDelta;
  final int? areaId;

  factory HotspotCell.fromFeature(Map<String, dynamic> feature) {
    final properties =
        (feature['properties'] as Map?)?.cast<String, dynamic>() ?? const {};
    final geometry = (feature['geometry'] as Map?)?.cast<String, dynamic>();
    final coordinates = (geometry?['coordinates'] as List?) ?? const [];
    return HotspotCell(
      cellId: properties['cell_id'] as String,
      year: (properties['year'] as num?)?.toInt() ?? 0,
      lat: coordinates.length > 1 ? (coordinates[1] as num).toDouble() : 0,
      lng: coordinates.isNotEmpty ? (coordinates[0] as num).toDouble() : 0,
      riskIndex: (properties['risk_index'] as num?)?.toDouble() ?? 0,
      riskBand: properties['risk_band'] as String? ?? 'safe',
      collisions: (properties['collision_count'] as num?)?.toInt() ?? 0,
      ksi: (properties['ksi_count'] as num?)?.toInt() ?? 0,
      topCondition: properties['top_condition'] as String?,
      topHour: (properties['top_hour'] as num?)?.toInt(),
      trendDelta: (properties['trend_delta'] as num?)?.toDouble(),
      areaId: (properties['area_id'] as num?)?.toInt(),
    );
  }

  factory HotspotCell.fromJson(Map<String, dynamic> json) {
    return HotspotCell(
      cellId: json['cell_id'] as String,
      year: (json['year'] as num?)?.toInt() ?? 0,
      lat: (json['center_lat'] as num?)?.toDouble() ?? 0,
      lng: (json['center_lng'] as num?)?.toDouble() ?? 0,
      riskIndex: (json['risk_index'] as num?)?.toDouble() ?? 0,
      riskBand: json['risk_band'] as String? ?? 'safe',
      collisions: (json['collision_count'] as num?)?.toInt() ?? 0,
      ksi: (json['ksi_count'] as num?)?.toInt() ?? 0,
      topCondition: json['top_condition'] as String?,
      topHour: (json['top_hour'] as num?)?.toInt(),
      trendDelta: (json['trend_delta'] as num?)?.toDouble(),
      areaId: (json['area_id'] as num?)?.toInt(),
    );
  }
}

class HotspotCollection {
  const HotspotCollection({
    required this.cells,
    required this.year,
    this.fromCache = false,
    this.cachedAt,
  });

  final List<HotspotCell> cells;
  final int? year;
  final bool fromCache;

  /// ISO-8601 UTC stamp of the last successful sync (only set for cache data).
  final String? cachedAt;

  factory HotspotCollection.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
    String? cachedAt,
  }) {
    final features = (json['features'] as List?) ?? const [];
    return HotspotCollection(
      cells: features
          .map(
            (feature) => HotspotCell.fromFeature(
              (feature as Map).cast<String, dynamic>(),
            ),
          )
          .toList(),
      year: (json['year'] as num?)?.toInt(),
      fromCache: fromCache,
      cachedAt: cachedAt,
    );
  }

  List<HotspotCell> get dangerous =>
      cells.where((cell) => cell.riskBand != 'safe').toList()
        ..sort((a, b) => b.riskIndex.compareTo(a.riskIndex));
}
