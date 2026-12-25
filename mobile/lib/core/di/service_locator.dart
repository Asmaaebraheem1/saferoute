import '../location/location_service.dart';
import '../network/api_client.dart';
import '../state/last_route.dart';
import '../storage/app_database.dart';
import '../storage/preferences.dart';
import '../../features/alerts/data/alerts_repository.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/map/data/hotspots_repository.dart';
import '../../features/predict/data/predict_repository.dart';
import '../../features/reports/data/reports_repository.dart';
import '../../features/saved/data/saved_repository.dart';
import '../../features/trips/data/trips_repository.dart';

/// Tiny hand-written locator: one instance per process, overridable in tests.
class ServiceLocator {
  ServiceLocator._();

  static ServiceLocator instance = ServiceLocator._();

  late Preferences preferences;
  late AppDatabase database;
  late ApiClient apiClient;
  late LocationService locationService;
  late AuthRepository authRepository;
  late HotspotsRepository hotspotsRepository;
  late PredictRepository predictRepository;
  late TripsRepository tripsRepository;
  late SavedRepository savedRepository;
  late AlertsRepository alertsRepository;
  late ReportsRepository reportsRepository;

  /// The most recent planned route, drawn by the map's "show route" button.
  final LastRouteStore lastRoute = LastRouteStore();

  bool _initialised = false;

  Future<void> init() async {
    if (_initialised) return;
    preferences = await Preferences.create();
    database = await AppDatabase.open();
    apiClient = ApiClient(
      preferences: preferences,
      onAuthFailure: () => preferences.clearTokens(),
    )..attachToken(preferences.accessToken);
    _wire();
    _initialised = true;
  }

  /// Used by tests with in-memory fakes.
  void override({
    required Preferences preferences,
    required AppDatabase database,
    required ApiClient apiClient,
  }) {
    this.preferences = preferences;
    this.database = database;
    this.apiClient = apiClient..attachToken(preferences.accessToken);
    _wire();
    _initialised = true;
  }

  void _wire() {
    locationService = const LocationService();
    authRepository = AuthRepository(api: apiClient, preferences: preferences);
    hotspotsRepository = HotspotsRepository(api: apiClient, database: database);
    predictRepository = PredictRepository(api: apiClient, database: database);
    tripsRepository = TripsRepository(api: apiClient);
    savedRepository = SavedRepository(api: apiClient);
    alertsRepository = AlertsRepository(api: apiClient);
    reportsRepository = ReportsRepository(api: apiClient);
  }
}
