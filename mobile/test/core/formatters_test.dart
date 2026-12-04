import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:saferoute/core/utils/formatters.dart';

void main() {
  test('distance switches to metres below one kilometre', () {
    expect(formatDistance(null), '-');
    expect(formatDistance(0.4), '400 m');
    expect(formatDistance(6.42), '6.4 km');
  });

  test('duration renders minutes and hours', () {
    expect(formatDuration(null), '-');
    expect(formatDuration(45), '45 min');
    expect(formatDuration(60), '1h');
    expect(formatDuration(95), '1h 35m');
  });

  test('hours use the locale suffix', () {
    expect(formatHour(0), '12 AM');
    expect(formatHour(13), '1 PM');
    expect(formatHour(18, arabic: true), '6 م');
    expect(formatHour(8, arabic: true), '8 ص');
  });

  test('iso date is stable for the API', () {
    expect(formatIsoDate(DateTime(2026, 12, 5)), '2026-12-05');
  });

  test('iso date keeps ascii digits under the arabic locale', () {
    Intl.defaultLocale = 'ar';
    expect(formatIsoDate(DateTime(2026, 12, 3)), '2026-12-03');
    Intl.defaultLocale = 'en';
  });
}
