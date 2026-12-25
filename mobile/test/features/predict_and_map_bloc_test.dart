import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saferoute/core/network/api_exception.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saferoute/features/map/data/hotspots_repository.dart';
import 'package:saferoute/features/map/domain/area.dart';
import 'package:saferoute/features/map/domain/hotspot.dart';
import 'package:saferoute/features/map/presentation/bloc/map_bloc.dart';
import 'package:saferoute/features/predict/data/predict_repository.dart';
import 'package:saferoute/features/predict/domain/prediction.dart';
import 'package:saferoute/features/predict/presentation/bloc/predict_bloc.dart';

class MockHotspotsRepository extends Mock implements HotspotsRepository {}

class MockPredictRepository extends Mock implements PredictRepository {}

const _cell = HotspotCell(
  cellId: '51.5074:-0.1278',
  year: 2025,
  lat: 51.5074,
  lng: -0.1278,
  riskIndex: 72,
  riskBand: 'danger',
  collisions: 14,
  ksi: 6,
  areaId: 1,
);

const _area = Area(
  id: 1,
  code: 'london-camden',
  name: 'Camden',
  region: 'London',
  lat: 51.5,
  lng: -0.14,
);

const _prediction = Prediction(
  probability: 0.41,
  riskScore: 41,
  riskBand: 'caution',
  threshold: 0.32,
  modelVersion: '2026.12.1',
  source: 'model',
  factors: [],
);

void main() {
  group('MapBloc', () {
    late MockHotspotsRepository repository;
    late Preferences preferences;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      preferences = await Preferences.create();
      repository = MockHotspotsRepository();
      when(
        () => repository.cells(
          year: any(named: 'year'),
          areaId: any(named: 'areaId'),
          minRisk: any(named: 'minRisk'),
          bbox: any(named: 'bbox'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const HotspotCollection(cells: [_cell], year: 2025),
      );
      when(() => repository.areas()).thenAnswer((_) async => [_area]);
    });

    blocTest<MapBloc, MapState>(
      'loading cells then areas marks the map ready',
      build: () => MapBloc(repository, preferences),
      act: (bloc) => bloc.add(const MapStarted()),
      expect: () => [
        isA<MapState>().having((s) => s.status, 'status', MapStatus.loading),
        isA<MapState>()
            .having((s) => s.status, 'status', MapStatus.ready)
            .having((s) => s.cells.length, 'cells', 1)
            .having((s) => s.dangerous.length, 'dangerous', 1),
      ],
    );

    blocTest<MapBloc, MapState>(
      'the saved map filter is applied to the cells',
      setUp: () async {
        await preferences.saveFilter(mode: 'car', when: 'any', serious: true);
        when(
          () => repository.cells(
            year: any(named: 'year'),
            areaId: any(named: 'areaId'),
            minRisk: any(named: 'minRisk'),
            bbox: any(named: 'bbox'),
            limit: any(named: 'limit'),
          ),
        ).thenAnswer(
          (_) async => const HotspotCollection(
            cells: [
              _cell,
              HotspotCell(
                cellId: '51.6000:-0.2000',
                year: 2025,
                lat: 51.6,
                lng: -0.2,
                riskIndex: 30,
                riskBand: 'safe',
                collisions: 4,
                ksi: 0,
              ),
            ],
            year: 2025,
          ),
        );
      },
      build: () => MapBloc(repository, preferences),
      act: (bloc) => bloc.add(const MapStarted()),
      expect: () => [
        isA<MapState>().having((s) => s.status, 'status', MapStatus.loading),
        isA<MapState>()
            .having((s) => s.status, 'status', MapStatus.ready)
            .having((s) => s.cells.length, 'cells', 1)
            .having((s) => s.cells.first.ksi, 'ksi', 6)
            .having((s) => s.filter.serious, 'serious filter', isTrue),
      ],
    );

    blocTest<MapBloc, MapState>(
      'cache fallback is flagged so the UI can warn',
      build: () {
        when(
          () => repository.cells(
            year: any(named: 'year'),
            areaId: any(named: 'areaId'),
            minRisk: any(named: 'minRisk'),
            bbox: any(named: 'bbox'),
            limit: any(named: 'limit'),
          ),
        ).thenAnswer(
          (_) async => const HotspotCollection(
            cells: [_cell],
            year: 2025,
            fromCache: true,
          ),
        );
        return MapBloc(repository, preferences);
      },
      act: (bloc) => bloc.add(const MapStarted()),
      expect: () => [
        isA<MapState>(),
        isA<MapState>().having((s) => s.fromCache, 'fromCache', isTrue),
      ],
    );

    blocTest<MapBloc, MapState>(
      'failures are stored for the error view',
      build: () {
        when(
          () => repository.cells(
            year: any(named: 'year'),
            areaId: any(named: 'areaId'),
            minRisk: any(named: 'minRisk'),
            bbox: any(named: 'bbox'),
            limit: any(named: 'limit'),
          ),
        ).thenThrow(
          const ApiException(
            code: 'network_error',
            message: 'offline',
            isNetwork: true,
          ),
        );
        return MapBloc(repository, preferences);
      },
      act: (bloc) => bloc.add(const MapStarted()),
      expect: () => [
        isA<MapState>(),
        isA<MapState>().having((s) => s.status, 'status', MapStatus.failure),
      ],
    );

    test('the home card focuses the saved home area', () {
      const westminster = Area(
        id: 2,
        code: 'london-westminster',
        name: 'Westminster',
        region: 'London',
        lat: 51.5,
        lng: -0.14,
      );
      const state = MapState(
        areas: [_area, westminster],
        homeAreaId: 2,
        cells: [
          _cell,
          HotspotCell(
            cellId: '51.49:-0.13',
            year: 2025,
            lat: 51.49,
            lng: -0.13,
            riskIndex: 40,
            riskBand: 'caution',
            collisions: 8,
            ksi: 2,
            areaId: 2,
            topCondition: 'wet road',
          ),
        ],
      );
      expect(state.focusArea?.id, 2);
      expect(state.focusCell?.cellId, '51.49:-0.13');
    });

    test('a tapped cell overrides the home area focus', () {
      const westminster = Area(
        id: 2,
        code: 'london-westminster',
        name: 'Westminster',
        region: 'London',
        lat: 51.5,
        lng: -0.14,
      );
      const state = MapState(
        areas: [_area, westminster],
        homeAreaId: 2,
        selectedCellId: '51.5074:-0.1278',
        cells: [
          _cell,
          HotspotCell(
            cellId: '51.49:-0.13',
            year: 2025,
            lat: 51.49,
            lng: -0.13,
            riskIndex: 40,
            riskBand: 'caution',
            collisions: 8,
            ksi: 2,
            areaId: 2,
          ),
        ],
      );
      expect(state.focusArea?.id, 1);
      expect(state.focusCell?.cellId, '51.5074:-0.1278');
    });

    test('without a home area the worst filtered cell drives the card', () {
      const state = MapState(
        areas: [_area],
        cells: [_cell],
      );
      expect(state.focusArea?.id, 1);
      expect(state.focusCell?.cellId, _cell.cellId);
    });
  });

  group('PredictBloc', () {
    late MockPredictRepository repository;

    setUp(() {
      repository = MockPredictRepository();
    });

    blocTest<PredictBloc, PredictState>(
      'a prediction reaches the ready state',
      build: () {
        when(
          () => repository.predict(
            lat: any(named: 'lat'),
            lng: any(named: 'lng'),
            cellId: any(named: 'cellId'),
            areaId: any(named: 'areaId'),
            hour: any(named: 'hour'),
            dayOfWeek: any(named: 'dayOfWeek'),
            month: any(named: 'month'),
            transportMode: any(named: 'transportMode'),
            ageBand: any(named: 'ageBand'),
            lightConditions: any(named: 'lightConditions'),
            weatherConditions: any(named: 'weatherConditions'),
            roadSurfaceConditions: any(named: 'roadSurfaceConditions'),
            speedLimit: any(named: 'speedLimit'),
            roadType: any(named: 'roadType'),
            junctionDetail: any(named: 'junctionDetail'),
          ),
        ).thenAnswer((_) async => _prediction);
        return PredictBloc(repository);
      },
      act: (bloc) => bloc.add(
        const PredictRequested(lat: 51.5, lng: -0.12, hour: 23, dayOfWeek: 5),
      ),
      expect: () => [
        isA<PredictState>().having(
          (s) => s.status,
          'status',
          PredictStatus.loading,
        ),
        isA<PredictState>()
            .having((s) => s.status, 'status', PredictStatus.ready)
            .having((s) => s.prediction?.riskBand, 'band', 'caution'),
      ],
    );

    blocTest<PredictBloc, PredictState>(
      'a missing model surfaces model_unavailable',
      build: () {
        when(
          () => repository.predict(
            lat: any(named: 'lat'),
            lng: any(named: 'lng'),
            cellId: any(named: 'cellId'),
            areaId: any(named: 'areaId'),
            hour: any(named: 'hour'),
            dayOfWeek: any(named: 'dayOfWeek'),
            month: any(named: 'month'),
            transportMode: any(named: 'transportMode'),
            ageBand: any(named: 'ageBand'),
            lightConditions: any(named: 'lightConditions'),
            weatherConditions: any(named: 'weatherConditions'),
            roadSurfaceConditions: any(named: 'roadSurfaceConditions'),
            speedLimit: any(named: 'speedLimit'),
            roadType: any(named: 'roadType'),
            junctionDetail: any(named: 'junctionDetail'),
          ),
        ).thenThrow(
          const ApiException(
            code: 'model_unavailable',
            message: 'no model',
            statusCode: 503,
          ),
        );
        return PredictBloc(repository);
      },
      act: (bloc) => bloc.add(
        const PredictRequested(lat: 51.5, lng: -0.12, hour: 8, dayOfWeek: 1),
      ),
      expect: () => [
        isA<PredictState>(),
        isA<PredictState>()
            .having((s) => s.status, 'status', PredictStatus.failure)
            .having(
              (s) => (s.error as ApiException).isModelUnavailable,
              'model',
              isTrue,
            ),
      ],
    );

    blocTest<PredictBloc, PredictState>(
      'best time loads 24 hours',
      build: () {
        when(
          () => repository.bestTime(
            lat: any(named: 'lat'),
            lng: any(named: 'lng'),
            date: any(named: 'date'),
            transportMode: any(named: 'transportMode'),
          ),
        ).thenAnswer(
          (_) async => BestTime(
            date: '2026-12-05',
            hours: List.generate(
              24,
              (hour) => BestTimeHour(
                hour: hour,
                probability: 0.2,
                riskScore: 20,
                riskBand: 'safe',
              ),
            ),
            safest: const [
              BestTimeHour(
                hour: 4,
                probability: 0.1,
                riskScore: 10,
                riskBand: 'safe',
              ),
            ],
          ),
        );
        return PredictBloc(repository);
      },
      act: (bloc) => bloc.add(
        const BestTimeRequested(lat: 51.5, lng: -0.12, date: '2026-12-05'),
      ),
      expect: () => [
        isA<PredictState>(),
        isA<PredictState>().having(
          (s) => s.bestTime?.hours.length,
          'hours',
          24,
        ),
      ],
    );
  });
}
