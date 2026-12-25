import '../../../core/network/api_client.dart';
import '../domain/trip.dart';

class TripsRepository {
  TripsRepository({required this.api});

  final ApiClient api;

  Future<TripPlan> plan({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    int? originAreaId,
    int? destAreaId,
    String transportMode = 'car',
    String? when,
    int? hour,
    int? dayOfWeek,
    int? month,
    String? ageBand,
    String? roadType,
    String? junctionDetail,
    int? speedLimit,
  }) async {
    final data = await api.post(
      '/trips/plan',
      body: {
        'origin': {
          'lat': originLat,
          'lng': originLng,
          if (originAreaId != null) 'area_id': originAreaId,
        },
        'destination': {
          'lat': destLat,
          'lng': destLng,
          if (destAreaId != null) 'area_id': destAreaId,
        },
        'transport_mode': transportMode,
        if (when != null) 'when': when,
        if (hour != null) 'hour': hour,
        if (dayOfWeek != null) 'day_of_week': dayOfWeek,
        if (month != null) 'month': month,
        if (ageBand != null) 'age_band': ageBand,
        if (roadType != null) 'road_type': roadType,
        if (junctionDetail != null) 'junction_detail': junctionDetail,
        if (speedLimit != null) 'speed_limit': speedLimit,
      },
    );
    return TripPlan.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<Trip> start({
    int? originAreaId,
    int? destAreaId,
    String transportMode = 'car',
  }) async {
    final data = await api.post(
      '/trips',
      body: {
        if (originAreaId != null) 'origin_area_id': originAreaId,
        if (destAreaId != null) 'dest_area_id': destAreaId,
        'transport_mode': transportMode,
      },
    );
    return Trip.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<List<Trip>> list({String? status, int perPage = 50}) async {
    final trips = <Trip>[];
    var page = 1;
    while (true) {
      final data = await api.get(
        '/trips',
        query: {'status': status, 'page': page, 'per_page': perPage},
      );
      final items = ((data as List?) ?? const [])
          .map((item) => Trip.fromJson((item as Map).cast<String, dynamic>()))
          .toList();
      trips.addAll(items);
      if (items.length < perPage || page >= 200) break;
      page++;
    }
    return trips;
  }

  Future<Trip> updateStatus(int id, String status) async {
    final data = await api.patch('/trips/$id', body: {'status': status});
    return Trip.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<TripSummary> summary(int id, {String locale = 'en'}) async {
    final data = await api.get('/trips/$id/summary');
    return TripSummary.fromJson(
      (data as Map).cast<String, dynamic>(),
      locale: locale,
    );
  }
}
