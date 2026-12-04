import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:saferoute/app.dart';
import 'package:saferoute/core/di/service_locator.dart';
import 'package:saferoute/core/router/app_router.dart';
import 'package:saferoute/features/trips/domain/trip.dart';

/// Drives every screen on a real device, saves a screenshot per screen and fails on any
/// Flutter exception (including layout overflows), so the ported UI is verified as rendered,
/// not merely compiled.
///
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/screens_test.dart -d <device>
///
/// Screenshots are written to the device's cache dir (`<cache>/shots`) and pulled with
/// `python scripts/collect_shots.py`.
/// Which language to render: `--dart-define=UI_LOCALE=en` (or `ar`, the app default).
const uiLocale = String.fromEnvironment('UI_LOCALE', defaultValue: 'ar');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const plan = TripPlan(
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
          [53.4808, -2.2426],
          [53.4750, -2.2275],
          [53.4700, -2.2300],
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
          [53.4808, -2.2426],
          [53.4700, -2.2400],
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
          [53.4808, -2.2426],
          [53.4650, -2.2350],
        ],
      ),
    ],
  );
  final selected = plan.routes.first;

  final screens = <(String, String, Map<String, dynamic>)>[
    ('splash', '/splash', {}),
    ('onboarding', '/onboarding', {}),
    ('login', '/login', {}),
    ('signup', '/signup', {}),
    ('forgot', '/forgot', {}),
    ('setup', '/setup', {}),
    ('main', '/home', {}),
    ('search', '/search', {}),
    ('place', '/place/${Uri.encodeComponent('53.4750:-2.2275')}', {}),
    ('filter', '/filter', {}),
    ('check', '/check', {}),
    ('result', '/result', {'plan': plan, 'hour': 18, 'dayOfWeek': 5, 'month': 12}),
    ('route', '/route', {'plan': plan, 'selected': selected, 'destName': 'City Centre'}),
    ('drive', '/drive', {'plan': plan, 'selected': selected}),
    ('summary', '/summary', {'tripId': 10, 'plan': plan, 'selected': selected}),
    ('best-time', '/best-time', {'lat': 53.4808, 'lng': -2.2426}),
    ('saved', '/saved', {}),
    ('alerts', '/alerts', {}),
    ('weekly', '/weekly', {}),
    ('compare', '/compare', {}),
    ('sos', '/sos', {}),
    ('share', '/share', {'tripId': 10, 'route': selected}),
    ('profile', '/profile', {}),
    ('settings', '/settings', {}),
    ('permissions', '/permissions', {}),
    ('how-it-works', '/how-it-works', {}),
  ];

  final shotDir = Directory('${Directory.systemTemp.path}/shots');

  setUpAll(() async {
    await shotDir.create(recursive: true);
    await ServiceLocator.instance.init();
    final locator = ServiceLocator.instance;
    // Signed in, so the pages render real data instead of guest empty states.
    await locator.preferences.setLocale(uiLocale);
    if (!locator.preferences.isLoggedIn) {
      try {
        await locator.authRepository.login(
          email: 'driver@saferoute.app',
          password: 'Driver12345',
        );
        locator.apiClient.attachToken(locator.preferences.accessToken);
      } catch (_) {
        // offline: screens still have to render their empty state
      }
    }
  });

  for (final (name, route, extra) in screens) {
    testWidgets('screen: $name', (tester) async {
      final router = AppRouter.create();
      // Navigate before the first frame: mounting /splash would let its own timer jump to
      // /home and replace the screen under test.
      router.go(route, extra: extra.isEmpty ? null : extra);

      final frame = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: frame, child: SafeRouteApp(router: router)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // let blocs finish their first fetch and any entry animation run
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(tester.takeException(), isNull, reason: '$name threw while rendering');

      // Capture the widget tree itself: `takeScreenshot` reuses a stale surface when the
      // app is pumped repeatedly in one process.
      final boundary = frame.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.75);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = data!.buffer.asUint8List();
      final file = File('${shotDir.path}/$name-$uiLocale.png');
      await file.writeAsBytes(bytes);

      // Stream the PNG through the test runner as well, in small chunks, so the host can
      // collect it even when the test package is uninstalled afterwards.
      final encoded = base64Encode(bytes);
      const size = 2000;
      final shotName = '$name-$uiLocale';
      for (var offset = 0; offset < encoded.length; offset += size) {
        final end = math.min(offset + size, encoded.length);
        // ignore: avoid_print
        print('SHOT $shotName ${offset ~/ size} ${encoded.substring(offset, end)}');
      }
      // ignore: avoid_print
      print('SHOT-END $shotName');
    });
  }
}
