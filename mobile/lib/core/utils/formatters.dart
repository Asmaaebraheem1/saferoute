import 'package:intl/intl.dart';

String formatDistance(num? km) {
  if (km == null) return '-';
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1)} km';
}

String formatDuration(num? minutes) {
  if (minutes == null) return '-';
  final total = minutes.round();
  if (total < 60) return '$total min';
  final hours = total ~/ 60;
  final rest = total % 60;
  return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
}

String formatHour(int hour, {bool arabic = false}) {
  final suffix = arabic ? (hour < 12 ? 'ص' : 'م') : (hour < 12 ? 'AM' : 'PM');
  final normalized = hour % 12 == 0 ? 12 : hour % 12;
  return '$normalized $suffix';
}

String formatDate(DateTime date) => DateFormat('EEE d MMM').format(date);

/// ISO date for API query strings. `Intl.defaultLocale` follows the UI language, which would
/// otherwise send Arabic-Indic digits and get rejected as an invalid date.
String formatIsoDate(DateTime date) {
  // Built by hand on purpose: `DateFormat` follows `Intl.defaultLocale`, which under Arabic
  // would emit Arabic-Indic digits and the API rejects that as an invalid date.
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-$month-$day';
}
