import 'package:equatable/equatable.dart';

import 'hotspot.dart';

/// The map filter chosen on the filter screen (`GET /areas/compare` and the map read it).
class MapFilter extends Equatable {
  const MapFilter({
    this.mode = 'car',
    this.when = 'any',
    this.serious = false,
  });

  /// Transport mode (`car`, `motorcycle`, `bicycle`, `walking`). The hotspot dataset
  /// carries no per-mode split, so this sets the default mode for trip checks instead.
  final String mode;

  /// `any`, `night` or `rain`.
  final String when;

  /// Only cells that recorded a KSI (serious or fatal) casualty.
  final bool serious;

  /// Whether the filter actually narrows the cells shown on the map.
  bool get isActive => when != 'any' || serious;

  MapFilter copyWith({String? mode, String? when, bool? serious}) => MapFilter(
        mode: mode ?? this.mode,
        when: when ?? this.when,
        serious: serious ?? this.serious,
      );

  static const _wetWords = [
    'wet',
    'rain',
    'snow',
    'fog',
    'ice',
    'poor',
    'مبلل',
    'مطر',
    'ثلج',
    'ضباب',
    'جليد',
    'سيئة',
  ];

  bool matches(HotspotCell cell) {
    if (serious && cell.ksi <= 0) return false;
    switch (when) {
      case 'night':
        final hour = cell.topHour;
        if (hour != null && hour >= 6 && hour < 19) return false;
      case 'rain':
        final condition = (cell.topCondition ?? '').toLowerCase();
        if (!_wetWords.any(condition.contains)) return false;
    }
    return true;
  }

  @override
  List<Object?> get props => [mode, when, serious];
}
