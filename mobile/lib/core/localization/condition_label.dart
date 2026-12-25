import 'app_localizations.dart';

/// Maps the English or Arabic hotspot `top_condition` labels (from the API or an older cached
/// payload) to the app's localized condition keys.
const Map<String, String> _conditionKeys = {
  'wet road': 'condition.wet',
  'rain': 'condition.wet',
  'طريق مبلل': 'condition.wet',
  'snow': 'condition.snow',
  'ثلج': 'condition.snow',
  'fog': 'condition.fog',
  'ضباب': 'condition.fog',
  'strong wind': 'condition.wind',
  'wind': 'condition.wind',
  'رياح قوية': 'condition.wind',
  'poor conditions': 'condition.poor',
  'other': 'condition.poor',
  'ظروف سيئة': 'condition.poor',
  'clear weather': 'condition.clear',
  'fine': 'condition.clear',
  'طقس صافٍ': 'condition.clear',
};

/// Localized label for a hotspot condition; unknown values are returned unchanged.
String conditionLabel(AppLocalizations l, String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final trimmed = raw.trim();
  final key = _conditionKeys[trimmed.toLowerCase()] ?? _conditionKeys[trimmed];
  return key == null ? trimmed : l.t(key);
}
