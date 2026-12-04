import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'core/di/service_locator.dart';
import 'core/localization/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/settings/presentation/bloc/settings_cubit.dart';

class SafeRouteApp extends StatefulWidget {
  const SafeRouteApp({super.key, this.router});

  /// Overrides the default router; used by the UI screenshot harness.
  final GoRouter? router;

  @override
  State<SafeRouteApp> createState() => _SafeRouteAppState();
}

class _SafeRouteAppState extends State<SafeRouteApp> {
  late final GoRouter _router = widget.router ?? AppRouter.create();

  @override
  Widget build(BuildContext context) {
    final locator = ServiceLocator.instance;

    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) =>
              AuthBloc(locator.authRepository)..add(const AuthStarted()),
        ),
        BlocProvider<SettingsCubit>(
          create: (_) => SettingsCubit(locator.preferences)..load(),
        ),
      ],
      child: BlocBuilder<SettingsCubit, AppSettings>(
        builder: (context, settings) {
          // Dates follow the chosen language (requires `initializeDateFormatting`).
          Intl.defaultLocale = settings.locale.toLanguageTag();
          return MaterialApp.router(
            title: 'SafeRoute',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.forLocale(settings.locale.languageCode),
            darkTheme: AppTheme.forLocale(settings.locale.languageCode),
            themeMode: ThemeMode.light,
            locale: settings.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
