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
      ];
}
