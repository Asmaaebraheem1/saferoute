import '../../../core/network/api_client.dart';
import '../domain/saved_place.dart';

class SavedRepository {
  SavedRepository({required this.api});

  final ApiClient api;

  Future<List<SavedPlace>> list() async {
    final data = await api.get('/saved-places');
    return ((data as List?) ?? const [])
        .map(
          (item) => SavedPlace.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList();
  }

  Future<SavedPlace> create({
    required String label,
    required double lat,
    required double lng,
    int? areaId,
  }) async {
    final data = await api.post(
      '/saved-places',
      body: {
        'label': label,
        'lat': lat,
        'lng': lng,
        if (areaId != null) 'area_id': areaId,
      },
    );
    return SavedPlace.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<void> delete(int id) => api.delete('/saved-places/$id');
}
