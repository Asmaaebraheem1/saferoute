class RouteOption {
  const RouteOption({
    required this.label,
    required this.riskScore,
    required this.riskBand,
    required this.distanceKm,
    required this.durationMin,
    required this.hotspots,
    required this.geometry,
    this.hotspotRisk,
    this.conditionRisk,
  });

  final String label;
  final double riskScore;
  final String riskBand;
  final double distanceKm;
  final int durationMin;
  final List<String> hotspots;
  final List<List<double>> geometry;

  /// Historical severity of the cells the route crosses (0-100).
  final double? hotspotRisk;

  /// Severity under the trip's current conditions from the ML artifact (0-100).
  final double? conditionRisk;

  factory RouteOption.fromJson(Map<String, dynamic> json) {
    final geometry = (json['geometry'] as Map?)?.cast<String, dynamic>();
    final coordinates = (geometry?['coordinates'] as List?) ?? const [];
    return RouteOption(
      label: json['label'] as String? ?? 'alternative',
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      riskBand: json['risk_band'] as String? ?? 'safe',
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
      durationMin: (json['duration_min'] as num?)?.toInt() ?? 0,
      hotspots: ((json['hotspots'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      geometry: coordinates
          .map(
            (point) => (point as List)
                .map((value) => (value as num).toDouble())
                .toList(),
          )
          .toList(),
      hotspotRisk: (json['hotspot_risk'] as num?)?.toDouble(),
      conditionRisk: (json['condition_risk'] as num?)?.toDouble(),
    );
  }
}

class TripPlan {
  const TripPlan({
    required this.routes,
    this.tripId,
    this.conditionProbability,
    this.conditionRisk,
    this.conditions,
    this.conditionsSource,
    this.conditionFactors = const [],
  });

  final List<RouteOption> routes;
  final int? tripId;

  /// Current-conditions prediction for the trip (the `condition` block of the plan).
  final double? conditionProbability;
  final double? conditionRisk;
  final Map<String, String?>? conditions;
  final String? conditionsSource;
  final List<String> conditionFactors;

  RouteOption get safest => routes.first;

  factory TripPlan.fromJson(Map<String, dynamic> json) {
    final routes = ((json['routes'] as List?) ?? const [])
        .map(
          (item) => RouteOption.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList();
    final trip = (json['trip'] as Map?)?.cast<String, dynamic>();
    final condition = (json['condition'] as Map?)?.cast<String, dynamic>();
    final rawConditions =
        (condition?['conditions'] as Map?)?.cast<String, dynamic>();
    final factors = ((condition?['factors'] as List?) ?? const [])
        .map((item) => ((item as Map)['feature'] as String?) ?? '')
        .where((feature) => feature.isNotEmpty)
        .toList();
    return TripPlan(
      routes: routes,
      tripId: (trip?['id'] as num?)?.toInt(),
      conditionProbability: (condition?['ksi_probability'] as num?)?.toDouble(),
      conditionRisk: (condition?['risk_score'] as num?)?.toDouble(),
      conditions: rawConditions?.map(
        (key, value) => MapEntry(key, value?.toString()),
      ),
      conditionsSource: condition?['conditions_source'] as String?,
      conditionFactors: factors,
    );
  }
}

class Trip {
  const Trip({
    required this.id,
    required this.status,
    required this.transportMode,
    required this.riskScore,
    required this.riskBand,
    required this.distanceKm,
    required this.hotspotsPassed,
    required this.routes,
    this.startedAt,
    this.endedAt,
    this.createdAt,
  });

  final int id;
  final String status;
  final String transportMode;
  final double riskScore;
  final String riskBand;
  final double distanceKm;
  final int hotspotsPassed;
  final List<RouteOption> routes;
  final String? startedAt;
  final String? endedAt;
  final String? createdAt;

  factory Trip.fromJson(Map<String, dynamic> json) {
    return Trip(
      id: json['id'] as int,
      status: json['status'] as String? ?? 'planned',
      transportMode: json['transport_mode'] as String? ?? 'car',
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      riskBand: json['risk_band'] as String? ?? 'safe',
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
      hotspotsPassed: (json['hotspots_passed'] as num?)?.toInt() ?? 0,
      routes: ((json['routes'] as List?) ?? const [])
          .map(
            (item) =>
                RouteOption.fromJson((item as Map).cast<String, dynamic>()),
          )
          .toList(),
      startedAt: json['started_at'] as String?,
      endedAt: json['ended_at'] as String?,
      createdAt: json['created_at'] as String?,
    );
  }
}

class TripSummary {
  const TripSummary({
    required this.tripId,
    required this.status,
    required this.distanceKm,
    required this.riskScore,
    required this.riskBand,
    required this.hotspotsPassed,
    required this.savedMinutes,
    required this.headline,
  });

  final int tripId;
  final String status;
  final double distanceKm;
  final double riskScore;
  final String riskBand;
  final int hotspotsPassed;
  final double savedMinutes;
  final String headline;

  factory TripSummary.fromJson(
    Map<String, dynamic> json, {
    String locale = 'en',
  }) {
    final saved = (json['saved_minutes'] as num?)?.toDouble() ?? 0;
    return TripSummary(
      tripId: (json['trip_id'] as num).toInt(),
      status: json['status'] as String? ?? 'completed',
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      riskBand: json['risk_band'] as String? ?? 'safe',
      hotspotsPassed: (json['hotspots_passed'] as num?)?.toInt() ?? 0,
      savedMinutes: saved < 0 ? 0 : saved,
      headline: (locale == 'ar' ? json['headline_ar'] : json['headline_en'])
              as String? ??
          '',
    );
  }
}
