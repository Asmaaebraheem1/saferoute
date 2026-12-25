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
import 'package:saferoute/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:saferoute/features/settings/presentation/how_it_works_page.dart';
import 'package:saferoute/features/settings/presentation/permissions_page.dart';
import 'package:saferoute/features/settings/presentation/settings_page.dart';

/// The panel named in the bug report is 1080 x 2400 **physical** pixels. Flutter lays out in
/// logical pixels, so the number that decides the layout is 1080 / dpr. This suite renders the
/// real screens at every logical size that a 1080 x 2400 panel resolves to on the densities
/// Android phones actually ship with (400-480 dpi), so "does it fit on my phone" is answered for
/// that exact panel rather than for a generic phone.
///
///   flutter test test/layout/device_1080x2400_test.dart

class Panel {
  const Panel(this.name, this.width, this.height, this.dpr);
  final String name;

  /// Logical size. `physical / dpr` is what a 1080 x 2400 screen reports at the stated density.
  final double width;
  final double height;
  final double dpr;

  double get physicalWidth => width * dpr;
  double get physicalHeight => height * dpr;
}

const panels = <Panel>[
  Panel('2400 @ 420dpi -> 411x914', 411, 914, 2.625),
  Panel('2400 @ 440dpi -> 393x873', 393, 873, 2.75),
  Panel('2400 @ 400dpi -> 432x960', 432, 960, 2.5),
  Panel('2400 @ 480dpi -> 360x800', 360, 800, 3.0),
  Panel('2400 @ 560dpi -> 308x686', 308, 686, 3.5),
];

final screens = <String, Widget Function()>{
  'login': () => const LoginPage(),
  'signup': () => const SignupPage(),
  'sos': () => const SosPage(),
  'permissions': () => const PermissionsPage(),
  'how-it-works': () => const HowItWorksPage(),
  'settings': () => const SettingsPage(),
};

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

  for (final panel in panels) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} fits ${panel.name}', (tester) async {
        await pumpPanel(tester, panel, entry.value());
        expect(tester.takeException(), isNull,
            reason: '${entry.key} overflowed on ${panel.name}');
      });
    }
  }

  testWidgets('1080x2400 screenshots for a visual check', (tester) async {
    final dir = Directory('build/layout-shots/1080x2400');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    for (final entry in screens.entries) {
      final key = GlobalKey();
      await pumpPanel(
        tester,
        panels.first,
        RepaintBoundary(key: key, child: entry.value()),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/layout-shots/1080x2400/${entry.key}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    expect(tester.takeException(), isNull);
  });
}

Future<void> pumpPanel(WidgetTester tester, Panel panel, Widget screen) async {
  tester.view.devicePixelRatio = panel.dpr;
  tester.view.physicalSize = ui.Size(panel.physicalWidth, panel.physicalHeight);
  // A tall modern phone: ~38 logical px status bar, ~27 px gesture bar.
  tester.view.padding =
      FakeViewPadding(top: 38 * panel.dpr, bottom: 27 * panel.dpr);
  tester.view.viewPadding =
      FakeViewPadding(top: 38 * panel.dpr, bottom: 27 * panel.dpr);
  addTearDown(tester.view.reset);

  final locator = ServiceLocator.instance;
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => AuthBloc(locator.authRepository)),
        BlocProvider<SettingsCubit>(
          create: (_) => SettingsCubit(locator.preferences)..load(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.forLocale('en'),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: screen,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}
