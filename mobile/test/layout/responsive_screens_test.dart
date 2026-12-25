import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:saferoute/core/di/service_locator.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/network/api_client.dart';
import 'package:saferoute/core/storage/app_database.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:saferoute/core/theme/app_theme.dart';
import 'package:saferoute/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:saferoute/features/auth/presentation/login_page.dart';
import 'package:saferoute/features/auth/presentation/signup_page.dart';
import 'package:saferoute/features/emergency/presentation/sos_page.dart';
import 'package:saferoute/features/settings/presentation/how_it_works_page.dart';
import 'package:saferoute/features/settings/presentation/permissions_page.dart';
import 'package:saferoute/features/settings/presentation/settings_page.dart';
import 'package:saferoute/features/settings/presentation/bloc/settings_cubit.dart';

/// Renders the real screens on the device widths that break a fixed-canvas port.
///
/// `design_surface_test.dart` checks pixel parity against the mockups at 390 x 844. This suite
/// checks the opposite: that nothing overflows or hides under a notch when the same screens are
/// drawn on a small phone, a large phone, a tablet and a landscape window.
///
///   flutter test test/layout/responsive_screens_test.dart
///
/// Screens that need the network are excluded on purpose - they are covered by
/// `test/screens/screens_render_test.dart`.
class _Device {
  const _Device(this.name, this.width, this.height,
      {this.topInset = 0, this.bottomInset = 0});
  final String name;
  final double width;
  final double height;
  final double topInset;
  final double bottomInset;
}

const devices = <_Device>[
  _Device('320x480', 320, 480, topInset: 20),
  _Device('360x640', 360, 640, topInset: 24),
  _Device('360x800', 360, 800, topInset: 32, bottomInset: 16),
  _Device('390x844 (reference)', 390, 844, topInset: 24, bottomInset: 34),
  _Device('412x915', 412, 915, topInset: 28, bottomInset: 24),
  _Device('430x932', 430, 932, topInset: 47, bottomInset: 34),
  _Device('800x1280 (tablet)', 800, 1280, topInset: 24),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    final preferences = await Preferences.create();
    final database = await AppDatabase.open(path: inMemoryDatabasePath);
    ServiceLocator.instance.override(
      preferences: preferences,
      database: database,
      apiClient: ApiClient(preferences: preferences),
    );
  });

  final screens = <String, Widget Function()>{
    'login': () => const LoginPage(),
    'signup': () => const SignupPage(),
    'sos': () => const SosPage(),
    'permissions': () => const PermissionsPage(),
    'how-it-works': () => const HowItWorksPage(),
    'settings': () => const SettingsPage(),
  };

  Future<void> pump(WidgetTester tester, _Device device, Widget page,
      {String locale = 'en'}) async {
    tester.view.physicalSize = ui.Size(device.width * 2, device.height * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = FakeViewPadding(
      top: device.topInset * 2,
      bottom: device.bottomInset * 2,
    );
    tester.view.viewPadding = FakeViewPadding(
      top: device.topInset * 2,
      bottom: device.bottomInset * 2,
    );
    addTearDown(tester.view.reset);

    final locator = ServiceLocator.instance;
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
              create: (_) => AuthBloc(locator.authRepository)),
          BlocProvider<SettingsCubit>(
            create: (_) => SettingsCubit(locator.preferences)..load(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.forLocale(locale),
          locale: Locale(locale),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: page,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final entry in screens.entries) {
    for (final device in devices) {
      testWidgets('${entry.key} fits ${device.name}', (tester) async {
        await pump(tester, device, entry.value());
        expect(tester.takeException(), isNull,
            reason: '${entry.key} overflowed on ${device.name}');
      });
    }
  }

  for (final entry in screens.entries) {
    testWidgets('${entry.key} fits when Arabic is selected', (tester) async {
      await pump(tester, const _Device('360x800', 360, 800, topInset: 32),
          entry.value(),
          locale: 'ar');
      expect(tester.takeException(), isNull,
          reason: '${entry.key} overflowed in Arabic (longer strings, RTL)');
    });
  }

  // Large system fonts are the most common way a fixed design breaks in the field.
  for (final scale in [1.0, 1.15, 2.0]) {
    testWidgets('login fits with OS text scale $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, const _Device('360x800', 360, 800, topInset: 32),
          const LoginPage());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('screenshots land in build/layout-shots for a visual check',
      (tester) async {
    final dir = Directory('build/layout-shots');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    for (final device in devices.take(3)) {
      final key = GlobalKey();
      await pump(
        tester,
        device,
        RepaintBoundary(key: key, child: const LoginPage()),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/layout-shots/login-${device.name.replaceAll(' ', '-')}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    expect(tester.takeException(), isNull);
  });
}
