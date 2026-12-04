import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/config/app_config.dart';
import 'package:saferoute/core/theme/app_theme.dart';
import 'package:saferoute/core/utils/risk.dart';

void main() {
  group('risk bands', () {
    test('maps scores with the documented thresholds', () {
      expect(riskBandForScore(0), 'safe');
      expect(riskBandForScore(34.9), 'safe');
      expect(riskBandForScore(35), 'caution');
      expect(riskBandForScore(64.9), 'caution');
      expect(riskBandForScore(65), 'danger');
      expect(riskBandForScore(100), 'danger');
    });

    test('uses the same thresholds as the API meta endpoint', () {
      expect(AppConfig.cautionAt, 35);
      expect(AppConfig.dangerAt, 65);
    });

    test('colours match the band', () {
      expect(riskColor('safe'), AppTheme.safe);
      expect(riskColor('caution'), AppTheme.caution);
      expect(riskColor('danger'), AppTheme.danger);
      expect(riskColor('unexpected'), AppTheme.safe);
    });

    test('probability converts to a 0-100 score', () {
      expect(scoreFromProbability(0.4123), closeTo(41.23, 0.001));
      expect(scoreFromProbability(1.4), 100);
      expect(scoreFromProbability(-1), 0);
      expect(percentLabel(0.4123), '41%');
    });

    test('numbers are compacted for the map chips', () {
      expect(compactNumber(999), '999');
      expect(compactNumber(1500), '1.5k');
      expect(compactNumber(2400000), '2.4M');
    });
  });
}
