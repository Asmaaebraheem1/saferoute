class PredictionFactor {
  const PredictionFactor({
    required this.feature,
    required this.contribution,
    required this.direction,
  });

  final String feature;
  final double contribution;
  final String direction;

  factory PredictionFactor.fromJson(Map<String, dynamic> json) {
    return PredictionFactor(
      feature: json['feature'] as String? ?? '',
      contribution: (json['contribution'] as num?)?.toDouble() ?? 0,
      direction: json['direction'] as String? ?? 'up',
    );
  }
}

class Prediction {
  const Prediction({
    required this.probability,
    required this.riskScore,
    required this.riskBand,
    required this.threshold,
    required this.modelVersion,
    required this.source,
    required this.factors,
    this.cellId,
    this.lat,
    this.lng,
    this.areaId,
    this.predictionId,
    this.explanationEn,
    this.explanationAr,
  });

  final double probability;
  final double riskScore;
  final String riskBand;
  final double threshold;
  final String modelVersion;
  final String source;
  final List<PredictionFactor> factors;
  final String? cellId;
  final double? lat;
  final double? lng;
  final int? areaId;
  final int? predictionId;
  final String? explanationEn;
  final String? explanationAr;

  bool get usesFallback => source == 'fallback';

  String explanation(String locale) =>
      locale == 'ar' ? (explanationAr ?? '') : (explanationEn ?? '');

  factory Prediction.fromJson(Map<String, dynamic> json) {
    final explanation = (json['explanation'] as Map?)?.cast<String, dynamic>();
    final factors = (json['factors'] as List?) ?? const [];
    return Prediction(
      probability: (json['ksi_probability'] as num?)?.toDouble() ?? 0,
      riskScore: (json['risk_score'] as num?)?.toDouble() ??
          ((json['ksi_probability'] as num?)?.toDouble() ?? 0) * 100,
      riskBand: json['risk_band'] as String? ?? 'safe',
      threshold: (json['threshold'] as num?)?.toDouble() ?? 0.5,
      modelVersion: json['model_version'] as String? ?? 'unknown',
      source: json['source'] as String? ?? 'model',
      factors: factors
          .map(
            (item) => PredictionFactor.fromJson(
              (item as Map).cast<String, dynamic>(),
            ),
          )
          .toList(),
      cellId: json['cell_id'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      areaId: (json['area_id'] as num?)?.toInt(),
      predictionId: (json['prediction_id'] as num?)?.toInt(),
      explanationEn: explanation?['en'] as String?,
      explanationAr: explanation?['ar'] as String?,
    );
  }
}

class BestTimeHour {
  const BestTimeHour({
    required this.hour,
    required this.probability,
    required this.riskScore,
    required this.riskBand,
  });

  final int hour;
  final double probability;
  final double riskScore;
  final String riskBand;

  factory BestTimeHour.fromJson(Map<String, dynamic> json) {
    return BestTimeHour(
      hour: (json['hour'] as num).toInt(),
      probability: (json['ksi_probability'] as num?)?.toDouble() ?? 0,
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0,
      riskBand: json['risk_band'] as String? ?? 'safe',
    );
  }
}

class BestTime {
  const BestTime({
    required this.date,
    required this.hours,
    required this.safest,
  });

  final String date;
  final List<BestTimeHour> hours;
  final List<BestTimeHour> safest;

  factory BestTime.fromJson(Map<String, dynamic> json) {
    final hours = ((json['hours'] as List?) ?? const [])
        .map(
          (item) =>
              BestTimeHour.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList();
    final safest = ((json['safest'] as List?) ?? const [])
        .map(
          (item) =>
              BestTimeHour.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList();
    return BestTime(
      date: json['date'] as String? ?? '',
      hours: hours,
      safest: safest,
    );
  }
}
