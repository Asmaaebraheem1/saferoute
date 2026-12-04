import '../../../core/network/api_client.dart';
import '../domain/weekly_report.dart';

class ReportsRepository {
  ReportsRepository({required this.api});

  final ApiClient api;

  Future<WeeklyReport> weekly({String? weekOf, String locale = 'en'}) async {
    final data = await api.get(
      '/reports/weekly',
      query: {'week_of': weekOf, 'locale': locale},
    );
    return WeeklyReport.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> areaReport(
    int areaId, {
    int? year,
    String locale = 'en',
  }) async {
    final data = await api.get(
      '/reports/area/$areaId',
      query: {'year': year, 'locale': locale},
    );
    return (data as Map).cast<String, dynamic>();
  }
}
