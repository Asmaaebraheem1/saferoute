part of 'map_bloc.dart';

enum MapStatus { initial, loading, ready, failure }

class MapState extends Equatable {
  const MapState({
    this.status = MapStatus.initial,
    this.cells = const [],
    this.areas = const [],
    this.year,
    this.areaId,
    this.selectedCellId,
    this.fromCache = false,
    this.cachedAt,
    this.error,
    this.filter = const MapFilter(),
    this.homeAreaId,
  });

  final MapStatus status;
  final List<HotspotCell> cells;
  final List<Area> areas;
  final int? year;
  final int? areaId;
  final String? selectedCellId;
  final bool fromCache;
  final String? cachedAt;
  final Object? error;

  /// Filter applied to `cells` (read from preferences on every [MapStarted]).
  final MapFilter filter;

  /// Saved home area of the signed-in user (`/auth/me` → `home_area_id`), if any.
  final int? homeAreaId;

  List<HotspotCell> get dangerous {
    final list = cells.where((cell) => cell.riskBand != 'safe').toList()
      ..sort((a, b) => b.riskIndex.compareTo(a.riskIndex));
    return list;
  }

  HotspotCell? get selected {
    for (final cell in cells) {
      if (cell.cellId == selectedCellId) return cell;
    }
    return null;
  }

  Area? _areaById(int? id) {
    if (id == null) return null;
    for (final area in areas) {
      if (area.id == id) return area;
    }
    return null;
  }

  /// The area the home card speaks about: the tapped spot, the explicit area filter, the
  /// user's saved home area, the area of the worst filtered cell, then the first area.
  Area? get focusArea {
    final picked = _areaById(selected?.areaId);
    if (picked != null) return picked;
    final filtered = _areaById(areaId);
    if (filtered != null) return filtered;
    final home = _areaById(homeAreaId);
    if (home != null) return home;
    for (final cell in dangerous) {
      final match = _areaById(cell.areaId);
      if (match != null) return match;
    }
    for (final cell in cells) {
      final match = _areaById(cell.areaId);
      if (match != null) return match;
    }
    return areas.isEmpty ? null : areas.first;
  }

  /// Worst cell of [focusArea] among the filtered cells (or the tapped cell itself).
  HotspotCell? get focusCell {
    final picked = selected;
    if (picked != null) return picked;
    final area = focusArea;
    if (area == null) {
      return dangerous.isNotEmpty
          ? dangerous.first
          : (cells.isNotEmpty ? cells.first : null);
    }
    HotspotCell? worst;
    for (final cell in cells) {
      if (cell.areaId != area.id) continue;
      if (worst == null || cell.riskIndex > worst.riskIndex) worst = cell;
    }
    return worst;
  }

  MapState copyWith({
    MapStatus? status,
    List<HotspotCell>? cells,
    List<Area>? areas,
    int? year,
    int? areaId,
    String? selectedCellId,
    bool? fromCache,
    String? cachedAt,
    Object? error,
    MapFilter? filter,
    int? homeAreaId,
  }) {
    return MapState(
      status: status ?? this.status,
      cells: cells ?? this.cells,
      areas: areas ?? this.areas,
      year: year ?? this.year,
      areaId: areaId ?? this.areaId,
      selectedCellId: selectedCellId ?? this.selectedCellId,
      fromCache: fromCache ?? this.fromCache,
      cachedAt: cachedAt ?? this.cachedAt,
      error: error,
      filter: filter ?? this.filter,
      homeAreaId: homeAreaId ?? this.homeAreaId,
    );
  }

  @override
  List<Object?> get props => [
        status,
        cells,
        areas,
        year,
        areaId,
        selectedCellId,
        fromCache,
        error,
        filter,
        homeAreaId,
      ];
}
