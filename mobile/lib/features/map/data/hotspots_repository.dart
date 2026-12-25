import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/app_database.dart';
import '../domain/area.dart';
import '../domain/hotspot.dart';

class HotspotsRepository {
  HotspotsRepository({required this.api, required this.database});

  final ApiClient api;
  final AppDatabase database;

  /// Network first, silent cache fallback (flagged with `fromCache`).
  Future<HotspotCollection> cells({
    int? year,
    int? areaId,
    double? minRisk,
    String? bbox,
    int limit = 200,
  }) async {
    try {
      final data = await api.get(
        '/hotspots',
        query: {
          'year': year,
          'area_id': areaId,
          'min_risk': minRisk,
          'bbox': bbox,
          'limit': limit,
        },
      );
      final json = (data as Map).cast<String, dynamic>();
      await database.saveHotspots(json, year ?? 0);
      await database.setMeta(
        'hotspots_synced_at',
        DateTime.now().toUtc().toIso8601String(),
      );
      return HotspotCollection.fromJson(json);
    } on ApiException catch (error) {
      if (!error.isNetwork) rethrow;
      final cached = await database.readHotspots(year: year);
      final stamp = await database.getMeta('hotspots_synced_at');
      return HotspotCollection.fromJson(
        cached,
        fromCache: true,
        cachedAt: stamp,
      );
    }
  }

  Future<HotspotCell> cell(String cellId, {int? year}) async {
    final data = await api.get('/hotspots/$cellId', query: {'year': year});
    return HotspotCell.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<List<Map<String, dynamic>>> timeline(String cellId) async {
    final data = await api.get('/hotspots/$cellId/timeline');
    return ((data as Map)['points'] as List).cast<Map<String, dynamic>>();
  }

  Future<List<Area>> areas({String? query}) async {
    try {
      final data = await api.get('/areas', query: {'q': query, 'per_page': 50});
      final items = (data as List).cast<Map<String, dynamic>>();
      await database.saveAreas(items);
      return items.map(Area.fromJson).toList();
    } on ApiException catch (error) {
      if (!error.isNetwork) rethrow;
      final cached = await database.readAreas();
      return cached.map(Area.fromJson).toList();
    }
  }

  Future<Area> area(int id) async {
    final data = await api.get('/areas/$id');
    return Area.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<AreaComparison> compare(int a, int b, {String? mode}) async {
    final data = await api.get(
      '/areas/compare',
      query: {'a': a, 'b': b, if (mode != null) 'mode': mode},
    );
    return AreaComparison.fromJson((data as Map).cast<String, dynamic>());
  }
}
