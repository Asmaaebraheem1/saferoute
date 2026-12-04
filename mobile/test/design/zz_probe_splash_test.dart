import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'package:saferoute/core/di/service_locator.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/theme/app_theme.dart';
import 'package:saferoute/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:saferoute/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:saferoute/features/splash/presentation/splash_page.dart';

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('probe splash geometry', (tester) async {
    await ServiceLocator.instance.init();
    const delegates = [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ];
    tester.view.physicalSize = const ui.Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 24 * 2);
    addTearDown(tester.view.reset);
    final frame = GlobalKey();
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (_, __) =>
              RepaintBoundary(key: frame, child: const SplashPage()),
        ),
        GoRoute(path: '/:rest', builder: (_, __) => const SizedBox.shrink()),
      ],
    );
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => AuthBloc(ServiceLocator.instance.authRepository),
        ),
        BlocProvider<SettingsCubit>(
          create: (_) =>
              SettingsCubit(ServiceLocator.instance.preferences)..load(),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.forLocale('en'),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: delegates,
        routerConfig: router,
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      final box = tester.renderObject<RenderBox>(find.byWidget(t));
      final o = box.localToGlobal(Offset.zero);
      stdout.writeln('TEXT "${t.data}" top=${o.dy} h=${box.size.height} w=${box.size.width} left=${o.dx}');
    }
    final boundary =
        frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/design-shots/zz_splash_probe.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
    await tester.pump(const Duration(seconds: 3));
  });
}
