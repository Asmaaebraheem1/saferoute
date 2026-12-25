import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/localization/condition_label.dart';

void main() {
  test('english and arabic have exactly the same keys', () {
    expect(AppStrings.ar.keys.toSet(), AppStrings.en.keys.toSet());
  });

  test('no string is empty in either language', () {
    for (final entry in AppStrings.en.entries) {
      expect(entry.value.trim(), isNotEmpty, reason: entry.key);
      expect(AppStrings.ar[entry.key]!.trim(), isNotEmpty, reason: entry.key);
    }
  });

  test('arabic strings really are arabic', () {
    final arabic = RegExp(r'[\u0600-\u06FF]');
    var translated = 0;
    for (final entry in AppStrings.ar.entries) {
      if (entry.key.startsWith('risk.') ||
          entry.key.startsWith('auth.transport.')) {
        continue;
      }
      if (arabic.hasMatch(entry.value)) translated++;
    }
    expect(translated, greaterThan(AppStrings.ar.length * 0.8));
  });

  test('the reference json matches the dart tables', () {
    final file = File('lib/core/localization/strings_source.json');
    expect(file.existsSync(), isTrue);
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(json.keys.toSet(), AppStrings.en.keys.toSet());
  });

  test('lookup falls back to english and interpolates', () {
    const english = AppLocalizations(Locale('en'));
    const arabic = AppLocalizations(Locale('ar'));
    expect(english.t('app.name'), 'SafeRoute');
    expect(arabic.t('app.name'), 'طريق آمن');
    expect(english.t('risk.danger'), 'Danger');
    expect(english.riskBand('caution'), 'Careful');
    expect(arabic.transport('car'), 'سيارة');
    expect(english.t('missing.key'), 'missing.key');
    expect(english.t('map.risk.cells', {'count': '12'}), '12 cells shown');
    expect(arabic.isArabic, isTrue);
  });

  test('hotspot conditions are localized from either language', () {
    const english = AppLocalizations(Locale('en'));
    const arabic = AppLocalizations(Locale('ar'));
    expect(conditionLabel(english, 'wet road'), 'Wet road');
    expect(conditionLabel(arabic, 'wet road'), 'طريق مبلل');
    expect(conditionLabel(arabic, 'طريق مبلل'), 'طريق مبلل');
    expect(conditionLabel(english, 'طريق مبلل'), 'Wet road');
    expect(conditionLabel(english, 'clear weather'), 'Clear weather');
    expect(conditionLabel(arabic, 'fog'), 'ضباب');
    expect(conditionLabel(arabic, 'unknown value'), 'unknown value');
    expect(conditionLabel(english, null), '');
  });
}
