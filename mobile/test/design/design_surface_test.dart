import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ffi' as ffi;

import 'package:sqlite3/open.dart' as sqlite3;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:saferoute/core/di/service_locator.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/network/api_client.dart';
import 'package:saferoute/core/storage/app_database.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:saferoute/core/theme/app_theme.dart';
import 'package:saferoute/features/alerts/data/alerts_repository.dart';
import 'package:saferoute/features/alerts/domain/alert.dart';
import 'package:saferoute/features/alerts/presentation/alerts_page.dart';
import 'package:saferoute/features/auth/data/auth_repository.dart';
import 'package:saferoute/features/auth/domain/user.dart';
import 'package:saferoute/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:saferoute/features/auth/presentation/forgot_password_page.dart';
import 'package:saferoute/features/auth/presentation/login_page.dart';
import 'package:saferoute/features/auth/presentation/profile_page.dart';
import 'package:saferoute/features/auth/presentation/setup_page.dart';
import 'package:saferoute/features/auth/presentation/signup_page.dart';
import 'package:saferoute/features/emergency/presentation/sos_page.dart';
import 'package:saferoute/features/map/data/hotspots_repository.dart';
import 'package:saferoute/features/map/domain/area.dart';
import 'package:saferoute/features/map/domain/hotspot.dart';
import 'package:saferoute/features/map/presentation/home_page.dart';
import 'package:saferoute/features/map/presentation/map_filter_page.dart';
import 'package:saferoute/features/map/presentation/place_details_page.dart';
import 'package:saferoute/features/map/presentation/search_page.dart';
import 'package:saferoute/features/onboarding/presentation/onboarding_page.dart';
import 'package:saferoute/features/predict/data/predict_repository.dart';
import 'package:saferoute/features/predict/domain/prediction.dart';
import 'package:saferoute/features/predict/presentation/best_time_page.dart';
import 'package:saferoute/features/predict/presentation/check_trip_page.dart';
import 'package:saferoute/features/predict/presentation/result_page.dart';
import 'package:saferoute/features/reports/data/reports_repository.dart';
import 'package:saferoute/features/reports/domain/weekly_report.dart';
import 'package:saferoute/features/reports/presentation/compare_page.dart';
import 'package:saferoute/features/reports/presentation/weekly_report_page.dart';
import 'package:saferoute/features/route/presentation/drive_page.dart';
import 'package:saferoute/features/route/presentation/route_page.dart';
import 'package:saferoute/features/route/presentation/trip_summary_page.dart';
import 'package:saferoute/features/saved/data/saved_repository.dart';
import 'package:saferoute/features/saved/domain/saved_place.dart';
import 'package:saferoute/features/saved/presentation/saved_page.dart';
import 'package:saferoute/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:saferoute/features/settings/presentation/how_it_works_page.dart';
import 'package:saferoute/features/settings/presentation/permissions_page.dart';
import 'package:saferoute/features/settings/presentation/settings_page.dart';
import 'package:saferoute/features/splash/presentation/splash_page.dart';
import 'package:saferoute/features/trips/data/trips_repository.dart';
import 'package:saferoute/features/trips/domain/trip.dart';
import 'package:saferoute/features/trips/presentation/share_trip_page.dart';

/// Renders every screen at the mockup's exact size (390 x 844, pixel ratio 2 → 780 x 1688)
/// with the sample data the mockups show, and writes a PNG per screen per language.
///
///   flutter test test/design/design_surface_test.dart
///   python ../../scripts/compare_ui.py --shots build/design-shots
///
/// The images are pixel-comparable with `design/preview/{en,ar}/*.png`, which is how the port is
/// checked against the design instead of being eyeballed.
const shotDirPath = 'build/design-shots';

class _Hotspots extends Mock implements HotspotsRepository {}

class _Predict extends Mock implements PredictRepository {}

class _Trips extends Mock implements TripsRepository {}

class _Saved extends Mock implements SavedRepository {}

class _Alerts extends Mock implements AlertsRepository {}

class _Reports extends Mock implements ReportsRepository {}

class _Auth extends Mock implements AuthRepository {}

// --------------------------------------------------------------------------------------
// Fixtures: the sample content of the mockups
// --------------------------------------------------------------------------------------
const _cell = HotspotCell(
  cellId: '53.4750:-2.2275',
  year: 2025,
  lat: 53.4750,
  lng: -2.2275,
  riskIndex: 71,
  riskBand: 'danger',
  collisions: 34,
  ksi: 9,
  topCondition: 'dark, wet roads',
  topHour: 21,
  trendDelta: 4,
  areaId: 10,
);

const _safeCell = HotspotCell(
  cellId: '53.4700:-2.2350',
  year: 2025,
  lat: 53.4700,
  lng: -2.2350,
  riskIndex: 18,
  riskBand: 'safe',
  collisions: 6,
  ksi: 1,
  topCondition: 'daylight, dry roads',
  topHour: 9,
  areaId: 10,
);

const _cautionCell = HotspotCell(
  cellId: '53.4650:-2.2400',
  year: 2025,
  lat: 53.4650,
  lng: -2.2400,
  riskIndex: 44,
  riskBand: 'caution',
  collisions: 18,
  ksi: 4,
  topCondition: 'dusk, light rain',
  topHour: 18,
  areaId: 9,
);

const _collection = HotspotCollection(
  cells: [_cell, _safeCell, _cautionCell],
  year: 2025,
  fromCache: false,
);

const _station = Area(
  id: 10,
  code: 'STN',
  name: 'Station Road',
  region: 'Greater Manchester',
  lat: 53.4750,
  lng: -2.2275,
  collisions: 34,
  ksiRate: 0.26,
  nightCollisions: 14,
  nightKsiRate: 0.36,
  rainCollisions: 9,
  rainKsiRate: 0.31,
  dangerousCells: 7,
  mode: 'car',
  modeCollisions: 21,
  modeKsiRate: 0.24,
  worstRiskIndex: 71,
);

const _camden = Area(
  id: 9,
  code: 'CMD',
  name: 'Camden',
  region: 'Greater Manchester',
  lat: 53.4650,
  lng: -2.2400,
  collisions: 21,
  ksiRate: 0.19,
  nightCollisions: 10,
  nightKsiRate: 0.28,
  rainCollisions: 6,
  rainKsiRate: 0.22,
  dangerousCells: 4,
  mode: 'car',
  modeCollisions: 15,
  modeKsiRate: 0.20,
  worstRiskIndex: 44,
);

const _prediction = Prediction(
  probability: 0.41,
  riskScore: 41,
  riskBand: 'caution',
  threshold: 0.29,
  modelVersion: '2026.12.03',
  source: 'model',
  factors: [
    // The model's own labels: `<feature>=<value>`, sorted by |contribution| like the API.
    PredictionFactor(
        feature: 'light_conditions=Darkness - no lighting at all',
        contribution: 0.18,
        direction: 'up'),
    PredictionFactor(
        feature: 'speed_limit=60', contribution: 0.12, direction: 'up'),
    PredictionFactor(
        feature: 'weather_conditions=Rain',
        contribution: 0.09,
        direction: 'up'),
    PredictionFactor(
        feature: 'road_surface_conditions=Wet or damp',
        contribution: -0.04,
        direction: 'down'),
  ],
  cellId: '53.4750:-2.2275',
  lat: 53.4750,
  lng: -2.2275,
  predictionId: 7,
  explanationEn:
      'Dark, wet roads at this hour make a serious injury more likely here.',
  explanationAr:
      'الطريق المظلم والمبلل في هذه الساعة يزيد احتمال الإصابة الخطيرة هنا.',
);

const _plan = TripPlan(
  tripId: 10,
  routes: [
    RouteOption(
      label: 'safest',
      riskScore: 18,
      riskBand: 'safe',
      distanceKm: 7.4,
      durationMin: 19,
      hotspots: ['53.4750:-2.2275'],
      geometry: [
        [-2.2426, 53.4808],
        [-2.2275, 53.4750],
        [-2.2300, 53.4700],
      ],
    ),
    RouteOption(
      label: 'fastest',
      riskScore: 71,
      riskBand: 'danger',
      distanceKm: 6.1,
      durationMin: 14,
      hotspots: ['53.4750:-2.2275', '53.4700:-2.2400'],
      geometry: [
        [-2.2426, 53.4808],
        [-2.2400, 53.4700],
      ],
    ),
    RouteOption(
      label: 'alternative',
      riskScore: 44,
      riskBand: 'caution',
      distanceKm: 8.2,
      durationMin: 24,
      hotspots: ['53.4700:-2.2400'],
      geometry: [
        [-2.2426, 53.4808],
        [-2.2350, 53.4650],
      ],
    ),
  ],
);

/// Same five hours the mockup lists: 2 pm, 4 pm (safest), 5 pm, 7 pm, 10 pm.
const _bestTime = BestTime(
  date: '2026-12-03',
  hours: [
    BestTimeHour(hour: 14, probability: 0.18, riskScore: 18, riskBand: 'safe'),
    BestTimeHour(hour: 16, probability: 0.22, riskScore: 22, riskBand: 'safe'),
    BestTimeHour(
        hour: 17, probability: 0.48, riskScore: 48, riskBand: 'caution'),
    BestTimeHour(
        hour: 19, probability: 0.58, riskScore: 58, riskBand: 'caution'),
    BestTimeHour(
        hour: 22, probability: 0.74, riskScore: 74, riskBand: 'danger'),
  ],
  safest: [
    BestTimeHour(hour: 16, probability: 0.22, riskScore: 22, riskBand: 'safe'),
  ],
);

WeeklyReport _weekly() => WeeklyReport(
      periodStart: '2026-11-24',
      periodEnd: '2026-11-30',
      weekCollisions: 34,
      byDay: const [4, 6, 5, 7, 3, 5, 4],
      tips: [
        _ar
            ? 'رحلتك يوم الأربعاء 8:40 م كانت «انتبه». الخروج قبلها بساعة يجعلها آمنة.'
            : 'Your Wednesday 8:40 pm trip was Careful. Leaving 1 hour earlier '
                'would make it Safe.',
      ],
      busiestAreaName: _ar ? 'شارع المحطة' : 'Station Road',
      busiestAreaCollisions: 12,
      worstCellRisk: 71,
      worstCellId: '53.4750:-2.2275',
    );

const _summary = TripSummary(
  tripId: 10,
  status: 'completed',
  distanceKm: 7.4,
  riskScore: 18,
  riskBand: 'safe',
  hotspotsPassed: 2,
  savedMinutes: 6,
  headline: 'You chose the safest route — well done.',
);

/// The mockup arrives after a 24 min drive past two danger spots.
const _summaryRoute = RouteOption(
  label: 'safest',
  riskScore: 18,
  riskBand: 'safe',
  distanceKm: 7.4,
  durationMin: 24,
  hotspots: ['53.4750:-2.2275', '53.4700:-2.2400'],
  geometry: [
    [-2.2426, 53.4808],
    [-2.2350, 53.4650],
  ],
);

// --------------------------------------------------------------------------------------
// Per-screen sample data
//
// The mockups show different content per screen and per language (Saved lists three
// places, Search three recent areas, Compare two areas), and their copy is localized by
// the server in the real app (`?locale=ar` returns Arabic titles). The fixtures below
// answer with the sample data of the screen and language being rendered, which `shot()`
// sets right before the page is pumped.
// --------------------------------------------------------------------------------------

/// The screen being rendered (`saved`, `search`, `weekly`, ...).
String _screen = '';

/// The language being rendered; server-localized sample copy follows it.
String _lang = 'en';

bool get _ar => _lang == 'ar';

Area _area(
  int id,
  String nameEn,
  String nameAr,
  num worstRiskIndex, {
  String regionEn = 'Greater Manchester',
  String regionAr = 'مانشستر الكبرى',
  int? collisions,
  double? ksiRate,
  double? distanceKm,
}) {
  return Area(
    id: id,
    code: 'A$id',
    name: _ar ? nameAr : nameEn,
    region: _ar ? regionAr : regionEn,
    lat: 53.4750,
    lng: -2.2275,
    nameEn: nameEn,
    nameAr: nameAr,
    collisions: collisions,
    ksiRate: ksiRate,
    worstRiskIndex: worstRiskIndex.toDouble(),
    distanceKm: distanceKm,
  );
}

/// Areas per screen: the mockups show different ones (and different counts).
List<Area> _areasForScreen() {
  switch (_screen) {
    case 'search':
      // Recent: Station Road (Danger), Riverside Mall (Careful), North Park (Safe),
      // each with the distance the mockup prints under the name.
      return [
        _area(21, 'Station Road', 'شارع المحطة', 71,
            distanceKm: 2.1, ksiRate: 0.62),
        _area(22, 'Riverside Mall', 'مول ريفرسايد', 44,
            distanceKm: 4.8, ksiRate: 0.48),
        _area(23, 'North Park', 'الحديقة الشمالية', 18,
            distanceKm: 6.3, ksiRate: 0.12),
      ];
    case 'compare':
      // Camden is Careful, Islington is Safe — the mockup's verdict picks Islington.
      return [
        _area(31, 'Camden', 'كامدن', 44, collisions: 8, ksiRate: 0.42),
        _area(32, 'Islington', 'إزلنغتون', 18, collisions: 3, ksiRate: 0.19),
      ];
    case 'saved':
      // Only the pills' bands matter here: Safe, Careful, Careful.
      return [
        _area(11, 'North Park', 'الحديقة الشمالية', 18),
        _area(12, 'Riverside Mall', 'مول ريفرسايد', 44),
      ];
    case 'place':
      // The cell under the marker belongs to the mockup's own place, so the sheet
      // prints the name the design prints instead of a neighbouring area's.
      return [
        _area(10, 'High Street junction', 'تقاطع الشارع الرئيسي', 71,
            collisions: 34, ksiRate: 0.26),
        _camden,
      ];
    default:
      return [_station, _camden];
  }
}

/// A "today at 9:05" style stamp in the phone's own zone (the page groups by day).
String _at(int daysAgo, int hour, int minute) {
  final now = DateTime.now();
  final stamp = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: daysAgo))
      .add(Duration(hours: hour, minutes: minute));
  return stamp.toUtc().toIso8601String();
}

/// The most recent Monday that is at least two days old, so it lands in "Earlier" with
/// a weekday label ("Mon") on any weekday the suite runs on.
int _mondayOffset() {
  final sinceMonday = DateTime.now().weekday - 1; // 0 = Monday
  return sinceMonday >= 2 ? sinceMonday : sinceMonday + 7;
}

/// The five alerts of the mockup: three today, one yesterday, one on a Monday.
/// All read, because the mockup shows no unread state.
List<AppAlert> _alertsFor() {
  final alerts = <AppAlert>[
    AppAlert(
      id: 1,
      kind: 'weather',
      title: _ar ? 'بدأ المطر بالقرب منك' : 'Rain started near you',
      body: _ar
          ? 'منطقتك تغيّرت من آمن إلى انتبه.'
          : 'Your area changed from Safe to Careful.',
      isRead: true,
      createdAt: _at(0, 9, 5),
    ),
    AppAlert(
      id: 2,
      kind: 'hotspot',
      title: _ar ? 'مررت بمكان خطير' : 'Danger spot passed',
      body: _ar
          ? 'تقاطع الشارع الرئيسي — نبّهناك قبله بـ 400 م.'
          : 'High Street junction — you were warned 400 m before.',
      isRead: true,
      createdAt: _at(0, 9, 31),
      cellId: '53.4750:-2.2275',
    ),
    AppAlert(
      id: 3,
      kind: 'trip',
      title: _ar ? 'انتهت الرحلة' : 'Trip finished',
      body: _ar
          ? 'موقعي ← شارع المحطة. كانت رحلتك آمنة.'
          : 'My location → Station Road. Your trip was Safe.',
      isRead: true,
      createdAt: _at(0, 9, 55),
    ),
    AppAlert(
      id: 4,
      kind: 'dark',
      title: _ar ? 'الظلام يبدأ 4:10 م' : 'It gets dark at 4:10 pm',
      body: _ar
          ? 'رحلتك المعتادة الساعة 5 ستكون في الظلام.'
          : 'Your usual 5 pm trip will be in the dark.',
      isRead: true,
      createdAt: _at(1, 16, 10),
    ),
    AppAlert(
      id: 5,
      kind: 'spot',
      title: _ar ? 'مكان خطير جديد' : 'New danger spot',
      body: _ar
          ? 'دوار الحديقة أصبح مصنفاً «انتبه».'
          : 'Park roundabout is now marked Careful.',
      isRead: true,
      createdAt: _at(_mondayOffset(), 8, 0),
    ),
  ];
  // The weekly report only counts the alerts of its own week (the mockup shows four).
  return _screen == 'weekly' ? alerts.take(4).toList() : alerts;
}

/// The three saved places of the mockup; their area ids pick the pill's band.
List<SavedPlace> _placesFor() => [
      SavedPlace(
        id: 1,
        label: _ar ? 'المنزل' : 'Home',
        address: _ar ? '12 شارع البلوط' : '12 Oak Road',
        lat: 53.4808,
        lng: -2.2426,
        areaId: 11,
      ),
      SavedPlace(
        id: 2,
        label: _ar ? 'العمل' : 'Work',
        address: _ar ? 'مكتب وسط المدينة' : 'City Centre office',
        lat: 53.4750,
        lng: -2.2275,
        areaId: 12,
      ),
      SavedPlace(
        id: 3,
        label: _ar ? 'المدرسة' : 'School',
        address: _ar ? 'الشارع الأخضر' : 'Green Lane',
        lat: 53.4700,
        lng: -2.2350,
        areaId: 12,
      ),
    ];

/// Six trips inside the current week: five Safe, one Careful, two danger spots passed,
/// Tuesday the safest day — the weekly mockup's numbers.
List<Trip> _tripsFor() {
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));
  Trip trip(int id, int day, int hour, String band, int spots) => Trip(
        id: id,
        status: 'completed',
        transportMode: 'car',
        riskScore: band == 'safe' ? 18 : 44,
        riskBand: band,
        distanceKm: 7.4,
        hotspotsPassed: spots,
        routes: _plan.routes,
        createdAt: monday
            .add(Duration(days: day, hours: hour))
            .toUtc()
            .toIso8601String(),
      );
  return [
    trip(20, 0, 8, 'safe', 1), // Monday
    trip(21, 1, 8, 'safe', 1), // Tuesday
    trip(22, 1, 17, 'safe', 0), // Tuesday
    trip(23, 2, 20, 'caution', 0), // Wednesday 8:40 pm: the tip's trip
    trip(24, 3, 8, 'safe', 0), // Thursday
    trip(25, 4, 8, 'safe', 0), // Friday
  ];
}

const _user = AppUser(
  id: 2,
  email: 'driver@saferoute.app',
  displayName: 'Sara Ahmed',
  role: 'driver',
  locale: 'en',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (Platform.isLinux) {
      sqlite3.open.overrideFor(
        sqlite3.OperatingSystem.linux,
        () => ffi.DynamicLibrary.open('libsqlite3.so.0'),
      );
    }
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // The mockups draw the app in its normal state (onboarded, English/Arabic as requested),
    // so the shot must not include a first-run banner that the design never shows.
    SharedPreferences.setMockInitialValues({
      'settings.onboarded': true,
      'settings.locale': 'en',
    });
    Directory(shotDirPath).createSync(recursive: true);
  });

  setUp(() async {
    final preferences = await Preferences.create();
    final database = await AppDatabase.open(path: inMemoryDatabasePath);
    final locator = ServiceLocator.instance;
    locator.override(
      preferences: preferences,
      database: database,
      apiClient: ApiClient(preferences: preferences),
    );

    final hotspots = _Hotspots();
    when(() => hotspots.cells(
          minRisk: any(named: 'minRisk'),
          limit: any(named: 'limit'),
          year: any(named: 'year'),
          areaId: any(named: 'areaId'),
        )).thenAnswer((_) async => _collection);
    when(() => hotspots.cell(any())).thenAnswer((_) async => _cell);
    when(() => hotspots.timeline(any())).thenAnswer((_) async => const []);
    when(() => hotspots.areas(query: any(named: 'query')))
        .thenAnswer((_) async => _areasForScreen());
    when(() => hotspots.area(any())).thenAnswer((_) async => _station);
    when(() => hotspots.compare(any(), any(), mode: any(named: 'mode')))
        .thenAnswer(
      (_) async => const AreaComparison(
        a: _station,
        b: _camden,
        safer: 'b',
        difference: 12.4,
      ),
    );
    locator.hotspotsRepository = hotspots;

    final predict = _Predict();
    when(() => predict.predict(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          hour: any(named: 'hour'),
          dayOfWeek: any(named: 'dayOfWeek'),
          month: any(named: 'month'),
          cellId: any(named: 'cellId'),
          areaId: any(named: 'areaId'),
        )).thenAnswer((_) async => _prediction);
    when(() => predict.bestTime(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          date: any(named: 'date'),
          transportMode: any(named: 'transportMode'),
        )).thenAnswer((_) async => _bestTime);
    when(() => predict.history(page: any(named: 'page')))
        .thenAnswer((_) async => [_prediction]);
    locator.predictRepository = predict;

    final trips = _Trips();
    when(() => trips.plan(
          originLat: any(named: 'originLat'),
          originLng: any(named: 'originLng'),
          destLat: any(named: 'destLat'),
          destLng: any(named: 'destLng'),
          transportMode: any(named: 'transportMode'),
          when: any(named: 'when'),
        )).thenAnswer((_) async => _plan);
    when(() => trips.list(
          status: any(named: 'status'),
          perPage: any(named: 'perPage'),
        )).thenAnswer((_) async => _tripsFor());
    when(() => trips.summary(any(), locale: any(named: 'locale')))
        .thenAnswer((_) async => _summary);
    when(() => trips.updateStatus(any(), any()))
        .thenAnswer((_) async => _tripsFor().first);
    locator.tripsRepository = trips;

    final saved = _Saved();
    when(() => saved.list()).thenAnswer((_) async => _placesFor());
    locator.savedRepository = saved;

    final alerts = _Alerts();
    when(() => alerts.list(
          locale: any(named: 'locale'),
          unreadOnly: any(named: 'unreadOnly'),
        )).thenAnswer((_) async => _alertsFor());
    when(() => alerts.sos(lat: any(named: 'lat'), lng: any(named: 'lng')))
        .thenAnswer((_) async => ['999', '112']);
    locator.alertsRepository = alerts;

    final reports = _Reports();
    when(() => reports.weekly(
        weekOf: any(named: 'weekOf'),
        locale: any(named: 'locale'))).thenAnswer((_) async => _weekly());
    locator.reportsRepository = reports;

    final auth = _Auth();
    when(() => auth.me()).thenAnswer((_) async => _user);
    when(() => auth.preferences).thenReturn(preferences);
    locator.authRepository = auth;
  });

  Future<void> shot(
      WidgetTester tester, String name, Widget page, String lang) async {
    // The mocks answer with this screen's sample data; Alerts and Search only show
    // their content when a user is signed in, exactly like the real app.
    _screen = name;
    _lang = lang;
    if (name == 'alerts' || name == 'search') {
      await ServiceLocator.instance.preferences
          .saveTokens(accessToken: 'sample', refreshToken: 'sample');
    }
    // The profile mockup prints the cached user in the reader's own language
    // (both files are drawn for "Sara Ahmed"), and only that page reads the cache.
    if (name == 'profile') {
      await ServiceLocator.instance.preferences.saveUser(
        id: 2,
        email: 'sara@example.com',
        displayName: lang == 'ar' ? 'سارة أحمد' : 'Sara Ahmed',
        role: 'driver',
      );
    }
    // Surface layout errors with their widget context instead of only the exception text.
    final defaultOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      FlutterError.dumpErrorToConsole(details, forceReport: true);
      defaultOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = defaultOnError);
    tester.view.physicalSize = const ui.Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 24 * 2);
    addTearDown(tester.view.reset);

    final frame = GlobalKey();

    Widget host(Widget child, {GoRouter? router}) {
      const delegates = [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ];
      return MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (_) => AuthBloc(ServiceLocator.instance.authRepository),
          ),
          BlocProvider<SettingsCubit>(
            create: (_) =>
                SettingsCubit(ServiceLocator.instance.preferences)..load(),
          ),
        ],
        child: router == null
            ? MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.forLocale(lang),
                locale: Locale(lang),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: delegates,
                home: child,
              )
            : MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.forLocale(lang),
                locale: Locale(lang),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: delegates,
                routerConfig: router,
              ),
      );
    }

    // Splash navigates on a timer, so it needs a router above it (as in the real app).
    final router = name == 'splash'
        ? GoRouter(
            initialLocation: '/splash',
            routes: [
              GoRoute(
                path: '/splash',
                builder: (_, __) => RepaintBoundary(key: frame, child: page),
              ),
              GoRoute(
                path: '/:rest',
                builder: (_, __) => const SizedBox.shrink(),
              ),
            ],
          )
        : null;

    await tester.pumpWidget(
      host(RepaintBoundary(key: frame, child: page), router: router),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    final boundary =
        frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shotDirPath/$name-$lang.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
    // Let one-off timers (splash navigation, tooltips) fire before the test ends, otherwise
    // they surface as "timer still pending" in the *next* test.
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull,
        reason: '$name threw while rendering');
  }

  final screens = <String, Widget>{
    'splash': const SplashPage(),
    'onboarding': const OnboardingPage(),
    'login': const LoginPage(),
    'signup': const SignupPage(),
    'forgot': const ForgotPasswordPage(),
    'setup': const SetupPage(),
    'profile': const ProfilePage(),
    'main': const HomePage(),
    'search': const SearchPage(),
    'place': const PlaceDetailsPage(identifier: '53.4750:-2.2275'),
    'filter': const MapFilterPage(),
    'check': const CheckTripPage(),
    'result': const ResultPage(
      plan: _plan,
      hour: 18,
      dayOfWeek: 5,
      month: 12,
      mode: 'car',
    ),
    'route': RoutePage(plan: _plan, selected: _plan.routes.first),
    'drive': DrivePage(plan: _plan, selected: _plan.routes.first),
    'summary':
        const TripSummaryPage(tripId: 10, plan: _plan, selected: _summaryRoute),
    'best-time': const BestTimePage(lat: 53.4808, lng: -2.2426),
    'saved': const SavedPage(),
    'alerts': const AlertsPage(),
    'weekly': const WeeklyReportPage(),
    'compare': const ComparePage(),
    'sos': const SosPage(),
    'share': const ShareTripPage(tripId: 10, route: null),
    'settings': const SettingsPage(),
    'permissions': const PermissionsPage(),
    'how-it-works': const HowItWorksPage(),
  };

  for (final entry in screens.entries) {
    for (final lang in ['en', 'ar']) {
      testWidgets('${entry.key} [$lang] matches the design surface',
          (tester) async {
        await shot(tester, entry.key, entry.value, lang);
      });
    }
  }
}
