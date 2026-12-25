import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/features/alerts/domain/alert.dart';
import 'package:saferoute/features/auth/domain/user.dart';
import 'package:saferoute/features/map/domain/area.dart';
import 'package:saferoute/features/map/domain/hotspot.dart';
import 'package:saferoute/features/map/domain/map_filter.dart';
import 'package:saferoute/features/predict/domain/prediction.dart';
import 'package:saferoute/features/reports/domain/weekly_report.dart';
import 'package:saferoute/features/trips/domain/trip.dart';

void main() {
  group('user', () {
    test('reads the api payload', () {
      final user = AppUser.fromJson({
        'id': 4,
        'email': 'driver@saferoute.app',
        'display_name': 'Sara',
        'role': 'driver',
        'locale': 'ar',
        'transport_mode': 'bicycle',
        'age_band': '25-34',
      });
      expect(user.id, 4);
      expect(user.transportMode, 'bicycle');
      expect(user.isAdmin, isFalse);
    });

    test('session unwraps tokens', () {
      final session = AuthSession.fromJson({
        'user': {
          'id': 1,
          'email': 'a@b.com',
          'display_name': 'A',
          'role': 'admin',
          'locale': 'en',
        },
        'access_token': 'a',
        'refresh_token': 'r',
      });
      expect(session.accessToken, 'a');
      expect(session.user.isAdmin, isTrue);
    });
  });

  group('hotspots', () {
    test('reads a geojson feature', () {
      final cell = HotspotCell.fromFeature({
        'geometry': {
          'type': 'Point',
          'coordinates': [-0.1278, 51.5074],
        },
        'properties': {
          'cell_id': '51.5074:-0.1278',
          'year': 2025,
          'risk_index': 72.5,
          'risk_band': 'danger',
          'collision_count': 14,
          'ksi_count': 6,
        },
      });
      expect(cell.lat, 51.5074);
      expect(cell.lng, -0.1278);
      expect(cell.riskBand, 'danger');
      expect(cell.collisions, 14);
    });

    test('collection keeps dangerous cells sorted', () {
      final collection = HotspotCollection.fromJson({
        'year': 2025,
        'features': [
          {
            'geometry': {
              'coordinates': [0, 1],
            },
            'properties': {
              'cell_id': 'a',
              'risk_index': 40,
              'risk_band': 'caution',
            },
          },
          {
            'geometry': {
              'coordinates': [0, 2],
            },
            'properties': {
              'cell_id': 'b',
              'risk_index': 90,
              'risk_band': 'danger',
            },
          },
          {
            'geometry': {
              'coordinates': [0, 3],
            },
            'properties': {
              'cell_id': 'c',
              'risk_index': 10,
              'risk_band': 'safe',
            },
          },
        ],
      });
      expect(collection.cells.length, 3);
      expect(collection.dangerous.first.cellId, 'b');
      expect(collection.dangerous.length, 2);
    });
  });

  group('area', () {
    test('merges stats', () {
      final area = Area.fromJson({
        'id': 3,
        'code': 'london-camden',
        'name': 'كامدن',
        'region': 'لندن',
        'lat': 51.5,
        'lng': -0.14,
        'stats': {
          'collisions': 412,
          'ksi_rate': 0.31,
          'worst_cell': 'x',
          'worst_risk_index': 87.4,
        },
      });
      expect(area.collisions, 412);
      expect(area.ksiRate, closeTo(0.31, 0.001));
      expect(area.toJson()['code'], 'london-camden');
    });

    test('comparison exposes the verdict', () {
      final comparison = AreaComparison.fromJson({
        'a': {'id': 1, 'name': 'A', 'lat': 0, 'lng': 0},
        'b': {'id': 2, 'name': 'B', 'lat': 0, 'lng': 0},
        'verdict': {'safer': 'a', 'difference': 0.12},
      });
      expect(comparison.safer, 'a');
      expect(comparison.difference, 0.12);
    });
  });

  group('prediction', () {
    test('reads the documented response', () {
      final prediction = Prediction.fromJson({
        'ksi_probability': 0.41,
        'risk_score': 41.0,
        'risk_band': 'caution',
        'threshold': 0.32,
        'model_version': '2026.12.1',
        'source': 'model',
        'cell_id': '51.507:-0.128',
        'factors': [
          {
            'feature': 'weather_conditions=rain',
            'contribution': 0.083,
            'direction': 'up',
          },
        ],
        'explanation': {
          'en': 'Rain raises severity',
          'ar': 'المطر يرفع الخطورة',
        },
      });
      expect(prediction.riskBand, 'caution');
      expect(prediction.factors.first.direction, 'up');
      expect(prediction.explanation('ar'), 'المطر يرفع الخطورة');
      expect(prediction.usesFallback, isFalse);
    });

    test('best time keeps the ranked hours', () {
      final best = BestTime.fromJson({
        'date': '2026-12-05',
        'hours': [
          {
            'hour': 4,
            'ksi_probability': 0.12,
            'risk_score': 12,
            'risk_band': 'safe',
          },
        ],
        'safest': [
          {
            'hour': 4,
            'ksi_probability': 0.12,
            'risk_score': 12,
            'risk_band': 'safe',
          },
        ],
      });
      expect(best.hours.single.hour, 4);
      expect(best.safest.single.riskBand, 'safe');
    });
  });

  group('trips', () {
    test('plan reads routes and the saved trip id', () {
      final plan = TripPlan.fromJson({
        'routes': [
          {
            'label': 'safest',
            'risk_score': 34.2,
            'risk_band': 'caution',
            'distance_km': 6.4,
            'duration_min': 22,
            'hotspots': ['a', 'b'],
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [-0.1, 51.5],
                [-0.11, 51.51],
              ],
            },
          },
        ],
        'trip': {'id': 12},
      });
      expect(plan.tripId, 12);
      expect(plan.safest.distanceKm, 6.4);
      expect(plan.safest.geometry.length, 2);
      expect(plan.safest.geometry.first.last, 51.5);
      expect(plan.conditionRisk, isNull);
      expect(plan.safest.conditionRisk, isNull);
    });

    test('plan reads the condition block and the blended route risk', () {
      final plan = TripPlan.fromJson({
        'condition': {
          'ksi_probability': 0.1631,
          'risk_score': 16.3,
          'risk_band': 'safe',
          'conditions_source': 'forecast',
          'conditions': {
            'light_conditions': 'daylight',
            'weather_conditions': 'rain',
            'road_surface_conditions': 'wet',
          },
          'factors': [
            {'feature': 'transport_mode=motorcycle', 'contribution': 0.4},
          ],
        },
        'routes': [
          {
            'label': 'safest',
            'risk_score': 26.3,
            'risk_band': 'safe',
            'hotspot_risk': 33.0,
            'condition_risk': 16.3,
            'distance_km': 6.4,
            'duration_min': 22,
            'hotspots': ['a'],
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [-0.1, 51.5],
                [-0.11, 51.51],
              ],
            },
          },
        ],
      });
      expect(plan.conditionProbability, 0.1631);
      expect(plan.conditionRisk, 16.3);
      expect(plan.conditionsSource, 'forecast');
      expect(plan.conditions?['weather_conditions'], 'rain');
      expect(plan.conditionFactors, ['transport_mode=motorcycle']);
      expect(plan.safest.hotspotRisk, 33.0);
      expect(plan.safest.conditionRisk, 16.3);
      expect(plan.safest.riskScore, 26.3);
    });

    test('summary picks the locale headline', () {
      final summary = TripSummary.fromJson({
        'trip_id': 3,
        'status': 'completed',
        'distance_km': 6.4,
        'risk_score': 20,
        'risk_band': 'safe',
        'hotspots_passed': 1,
        'saved_minutes': -4,
        'headline_en': 'Stayed safer',
        'headline_ar': 'أكثر أماناً',
      }, locale: 'ar');
      expect(summary.headline, 'أكثر أماناً');
      expect(summary.savedMinutes, 0);
    });
  });

  test('weekly report finds the peak day', () {
    final report = WeeklyReport.fromJson({
      'period_start': '2026-12-01',
      'period_end': '2026-12-07',
      'week_collisions': 12,
      'by_day': [
        {'day_of_week': 1, 'collisions': 1},
        {'day_of_week': 2, 'collisions': 5},
        {'day_of_week': 3, 'collisions': 2},
        {'day_of_week': 4, 'collisions': 1},
        {'day_of_week': 5, 'collisions': 2},
        {'day_of_week': 6, 'collisions': 1},
        {'day_of_week': 7, 'collisions': 0},
      ],
      'tips': ['slow down'],
      'busiest_area': {'name': 'Camden', 'collisions': 4},
    });
    expect(report.peakDay, 2);
    expect(report.busiestAreaName, 'Camden');
    expect(report.byDay.length, 7);
  });

  test('alert parses', () {
    final alert = AppAlert.fromJson({
      'id': 31,
      'kind': 'weather',
      'title': 'Rain',
      'body': 'Wet roads',
      'is_read': false,
      'created_at': '2026-12-03T10:00:00',
    });
    expect(alert.isRead, isFalse);
    expect(alert.kind, 'weather');
  });

  group('area stats', () {
    test('reads the compare stats block', () {
      final area = Area.fromJson({
        'id': 1,
        'code': 'london-camden',
        'name': 'Camden',
        'region': 'London',
        'lat': 51.5,
        'lng': -0.14,
        'stats': {
          'collisions': 164,
          'ksi_rate': 0.36,
          'night_collisions': 81,
          'night_ksi_rate': 0.42,
          'rain_collisions': 58,
          'rain_ksi_rate': 0.39,
          'dangerous_cells': 23,
          'mode': 'car',
          'mode_collisions': 101,
          'mode_ksi_rate': 0.31,
          'worst_risk_index': 94.0,
        },
      });
      expect(area.collisions, 164);
      expect(area.nightKsiRate, 0.42);
      expect(area.rainCollisions, 58);
      expect(area.dangerousCells, 23);
      expect(area.mode, 'car');
      expect(area.modeKsiRate, 0.31);
    });

    test('comparison carries the verdict basis and mode', () {
      final comparison = AreaComparison.fromJson({
        'a': {
          'id': 1,
          'name': 'A',
          'stats': {'collisions': 10}
        },
        'b': {
          'id': 2,
          'name': 'B',
          'stats': {'collisions': 20}
        },
        'verdict': {
          'safer': 'a',
          'difference': 0.12,
          'basis': 'mode_ksi_rate',
          'mode': 'walking',
        },
      });
      expect(comparison.safer, 'a');
      expect(comparison.basis, 'mode_ksi_rate');
      expect(comparison.mode, 'walking');
      expect(comparison.a.collisions, 10);
    });
  });

  group('map filter', () {
    const danger = HotspotCell(
      cellId: 'a',
      year: 2025,
      lat: 51.5,
      lng: -0.1,
      riskIndex: 80,
      riskBand: 'danger',
      collisions: 20,
      ksi: 8,
      topHour: 22,
      topCondition: 'wet road',
    );
    const mild = HotspotCell(
      cellId: 'b',
      year: 2025,
      lat: 51.6,
      lng: -0.2,
      riskIndex: 30,
      riskBand: 'safe',
      collisions: 4,
      ksi: 0,
      topHour: 10,
      topCondition: 'clear weather',
    );

    test('default filter keeps everything and is inactive', () {
      const filter = MapFilter();
      expect(filter.isActive, isFalse);
      expect(filter.matches(danger), isTrue);
      expect(filter.matches(mild), isTrue);
    });

    test('serious only keeps cells with KSI casualties', () {
      const filter = MapFilter(serious: true);
      expect(filter.isActive, isTrue);
      expect(filter.matches(danger), isTrue);
      expect(filter.matches(mild), isFalse);
    });

    test('night keeps cells whose peak hour is at night', () {
      const filter = MapFilter(when: 'night');
      expect(filter.matches(danger), isTrue);
      expect(filter.matches(mild), isFalse);
    });

    test('rain keeps cells whose top condition is wet or poor', () {
      const filter = MapFilter(when: 'rain');
      expect(filter.matches(danger), isTrue);
      expect(filter.matches(mild), isFalse);
      expect(
        filter.matches(
          const HotspotCell(
            cellId: 'c',
            year: 2025,
            lat: 51.5,
            lng: -0.1,
            riskIndex: 70,
            riskBand: 'danger',
            collisions: 10,
            ksi: 3,
            topCondition: 'طريق مبلل',
          ),
        ),
        isTrue,
      );
    });
  });
}
