import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/preferences.dart';
import '../../../map/data/hotspots_repository.dart';
import '../../../map/domain/area.dart';
import '../../../map/domain/hotspot.dart';
import '../../../map/domain/map_filter.dart';

part 'map_event.dart';
part 'map_state.dart';

class MapBloc extends Bloc<MapEvent, MapState> {
  MapBloc(this._repository, this._preferences) : super(const MapState()) {
    on<MapStarted>(_onStarted);
    on<MapYearChanged>(_onYearChanged);
    on<MapAreaFiltered>(_onAreaFiltered);
    on<MapCellSelected>(_onCellSelected);
  }

  final HotspotsRepository _repository;
  final Preferences _preferences;

  MapFilter get _storedFilter => MapFilter(
        mode: _preferences.filterMode,
        when: _preferences.filterWhen,
        serious: _preferences.filterSerious,
      );

  Future<void> _onStarted(MapStarted event, Emitter<MapState> emit) async {
    emit(state.copyWith(status: MapStatus.loading, error: null));
    try {
      final filter = _storedFilter;
      final collection = await _repository.cells(
        year: state.year,
        areaId: state.areaId,
      );
      final areas = await _repository.areas();
      emit(
        state.copyWith(
          status: MapStatus.ready,
          cells: collection.cells.where(filter.matches).toList(),
          filter: filter,
          fromCache: collection.fromCache,
          cachedAt: collection.cachedAt,
          areas: areas,
          year: collection.year ?? state.year,
          homeAreaId: _preferences.homeAreaId,
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(status: MapStatus.failure, error: error));
    }
  }

  Future<void> _onYearChanged(
    MapYearChanged event,
    Emitter<MapState> emit,
  ) async {
    emit(state.copyWith(year: event.year, status: MapStatus.loading));
    add(const MapStarted());
  }

  Future<void> _onAreaFiltered(
    MapAreaFiltered event,
    Emitter<MapState> emit,
  ) async {
    emit(state.copyWith(areaId: event.areaId, status: MapStatus.loading));
    add(const MapStarted());
  }

  void _onCellSelected(MapCellSelected event, Emitter<MapState> emit) {
    emit(state.copyWith(selectedCellId: event.cellId));
  }
}
