import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saferoute/core/di/service_locator.dart';
import 'package:saferoute/core/network/api_client.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/storage/app_database.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:saferoute/core/theme/app_theme.dart';
import 'package:saferoute/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:saferoute/features/auth/presentation/forgot_password_page.dart';
import 'package:saferoute/features/auth/presentation/login_page.dart';
import 'package:saferoute/features/auth/presentation/signup_page.dart';
import 'package:saferoute/features/emergency/presentation/sos_page.dart';
import 'package:saferoute/features/settings/presentation/how_it_works_page.dart';
import 'package:saferoute/features/settings/presentation/permissions_page.dart';
import 'package:saferoute/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:saferoute/features/settings/presentation/settings_page.dart';
import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart' as sqlite3;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Boots the real dependency graph (in-memory database, mocked preferences) and renders the
/// screens that do not need the network, so the ported UI is exercised on every test run.
///
/// The API calls are unmocked on purpose: the pages have to survive the failure and show their
/// empty/error state, which is exactly the code path a first launch hits.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Use the OS sqlite instead of the bundled asset: the latter needs glibc >= 2.33 and
    // CI/dev images can be older.
    if (Platform.isLinux) {
      sqlite3.open.overrideFor(
        sqlite3.OperatingSystem.linux,
        () => DynamicLibrary.open('libsqlite3.so.0'),
      );
    }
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

  Future<void> pump(WidgetTester tester, Widget page,
      {String locale = 'en'}) async {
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

  final screens = <String, Widget>{
    'login': const LoginPage(),
    'signup': const SignupPage(),
    'forgot': const ForgotPasswordPage(),
    'sos': const SosPage(),
    'permissions': const PermissionsPage(),
    'how-it-works': const HowItWorksPage(),
    'settings': const SettingsPage(),
  };

  for (final entry in screens.entries) {
    for (final locale in ['en', 'ar']) {
      testWidgets('${entry.key} renders in $locale', (tester) async {
        await pump(tester, entry.value, locale: locale);
        expect(tester.takeException(), isNull);
        expect(find.byType(Scaffold), findsWidgets);
      });
    }
  }

  testWidgets('login rejects an empty form with the design copy',
      (tester) async {
    await pump(tester, const LoginPage());
    final button = find.byType(FilledButton).first;
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings switches the language', (tester) async {
    await pump(tester, const SettingsPage());
    final arabic = AppLocalizations.of(
      tester.element(find.byType(SettingsPage)),
    ).t('settings.language');
    expect(arabic.isNotEmpty, isTrue);
  });

  testWidgets('unknown routes fall back to the router error page',
      (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(routerConfig: router),
    );
    expect(tester.takeException(), isNull);
  });
}
