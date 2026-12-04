import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

Color riskColor(String band) {
  switch (band) {
    case 'danger':
      return AppTheme.danger;
    case 'caution':
      return AppTheme.caution;
    default:
      return AppTheme.safe;
  }
}

Color riskColorForScore(num score) {
  if (score >= AppConfig.dangerAt) return AppTheme.danger;
  if (score >= AppConfig.cautionAt) return AppTheme.caution;
  return AppTheme.safe;
}

String riskBandForScore(num score) {
  if (score >= AppConfig.dangerAt) return 'danger';
  if (score >= AppConfig.cautionAt) return 'caution';
  return 'safe';
}

/// 0..100 from a 0..1 probability, matching `risk_score` in the API.
double scoreFromProbability(num probability) =>
    (probability * 100).clamp(0, 100).toDouble();

String percentLabel(num probability) => '${(probability * 100).round()}%';

String compactNumber(num value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return value.round().toString();
}
