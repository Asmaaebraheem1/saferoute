import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/widgets/async_view.dart';
import 'package:saferoute/core/widgets/risk_badge.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('badge shows the band label in english', (tester) async {
    await tester.pumpWidget(_wrap(const RiskBadge(band: 'danger')));
    expect(find.text('Danger'), findsOneWidget);
  });

  testWidgets('badge shows the arabic label', (tester) async {
    await tester.pumpWidget(
      _wrap(const RiskBadge(band: 'caution'), locale: const Locale('ar')),
    );
    expect(find.text('انتبه'), findsOneWidget);
  });

  testWidgets('badge appends the score when given', (tester) async {
    await tester.pumpWidget(_wrap(const RiskBadge(band: 'safe', score: 18)));
    expect(find.text('Safe · 18'), findsOneWidget);
  });

  testWidgets('empty view renders its message and action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrap(
        EmptyView(
          message: 'Nothing here',
          action: TextButton(
            onPressed: () => tapped = true,
            child: const Text('Retry'),
          ),
        ),
      ),
    );
    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(tapped, isTrue);
  });

  testWidgets('error view maps a network failure to the friendly copy', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const ErrorView(error: _NetworkError())));
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });
}

class _NetworkError implements Exception {
  const _NetworkError();
}
