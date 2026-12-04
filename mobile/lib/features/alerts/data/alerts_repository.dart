import '../../../core/network/api_client.dart';
import '../domain/alert.dart';

class AlertsRepository {
  AlertsRepository({required this.api});

  final ApiClient api;

  Future<List<AppAlert>> list({
    bool unreadOnly = false,
    String locale = 'en',
  }) async {
    final data = await api.get(
      '/alerts',
      query: {
        if (unreadOnly) 'unread': 'true',
        'locale': locale,
        'per_page': 50,
      },
    );
    return ((data as List?) ?? const [])
        .map((item) => AppAlert.fromJson((item as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> markRead(int id) => api.patch('/alerts/$id/read');

  Future<void> markAllRead() => api.post('/alerts/read-all');

  Future<List<String>> sos({double? lat, double? lng}) async {
    final data = await api.post(
      '/sos',
      body: {if (lat != null) 'lat': lat, if (lng != null) 'lng': lng},
    );
    return ((data as Map)['dial'] as List)
        .map((item) => item.toString())
        .toList();
  }
}
