import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/app_database.dart';
import '../domain/prediction.dart';

class PredictRepository {
  PredictRepository({required this.api, required this.database});

  final ApiClient api;
  final AppDatabase database;

  Future<Prediction> predict({
    double? lat,
    double? lng,
    String? cellId,
    int? areaId,
    required int hour,
    required int dayOfWeek,
    int month = 1,
    String transportMode = 'car',
    String ageBand = '25-34',
    String? lightConditions,
    String? weatherConditions,
    String? roadSurfaceConditions,
    int? speedLimit,
    String roadType = 'single_carriageway',
    String? junctionDetail,
  }) async {
    final data = await api.post(
      '/predict',
      body: {
        if (cellId != null) 'cell_id': cellId,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        if (areaId != null) 'area_id': areaId,
        'hour': hour,
        'day_of_week': dayOfWeek,
        'month': month,
        'transport_mode': transportMode,
        'age_band': ageBand,
        // Left out unless the caller actually knows them: the server fills an empty
        // condition from the live forecast, and it cannot tell "unknown" from "fine".
        if (lightConditions != null) 'light_conditions': lightConditions,
        if (weatherConditions != null) 'weather_conditions': weatherConditions,
        if (roadSurfaceConditions != null)
          'road_surface_conditions': roadSurfaceConditions,
        if (speedLimit != null) 'speed_limit': speedLimit,
        'road_type': roadType,
        if (junctionDetail != null) 'junction_detail': junctionDetail,
      },
    );
    return Prediction.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<BestTime> bestTime({
    required double lat,
    required double lng,
    required String date,
    String transportMode = 'car',
  }) async {
    final data = await api.get(
      '/predict/best-time',
      query: {
        'lat': lat,
        'lng': lng,
        'date': date,
        'transport_mode': transportMode,
      },
    );
    return BestTime.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<List<Prediction>> history({int page = 1, int perPage = 20}) async {
    final data = await api.get(
      '/predict/history',
      query: {'page': page, 'per_page': perPage},
    );
    return ((data as List?) ?? const [])
        .map(
          (item) => Prediction.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList();
  }

  Future<String> explain({
    int? predictionId,
    Map<String, dynamic>? payload,
    required String locale,
  }) async {
    try {
      final data = await api.post(
        '/ai/explain',
        body: {
          if (predictionId != null) 'prediction_id': predictionId,
          if (payload != null) 'payload': payload,
          'locale': locale,
        },
      );
      return ((data as Map)['text'] as String?) ?? '';
    } on ApiException {
      return '';
    }
  }
}
