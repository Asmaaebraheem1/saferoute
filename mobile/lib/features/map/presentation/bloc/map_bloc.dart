import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../map/data/hotspots_repository.dart';
import '../../../map/domain/area.dart';
import '../../../map/domain/hotspot.dart';

part 'map_event.dart';
part 'map_state.dart';

class MapBloc extends Bloc<MapEvent, MapState> {
  MapBloc(this._repository) : super(const MapState()) {
    on<MapStarted>(_onStarted);
    on<MapYearChanged>(_onYearChanged);
    on<MapAreaFiltered>(_onAreaFiltered);
    on<MapCellSelected>(_onCellSelected);
  }

  final HotspotsRepository _repository;

  Future<void> _onStarted(MapStarted event, Emitter<MapState> emit) async {
    emit(state.copyWith(status: MapStatus.loading, error: null));
    try {
      final collection = await _repository.cells(
        year: state.year,
        areaId: state.areaId,
      );
      final areas = await _repository.areas();
      emit(
        state.copyWith(
          status: MapStatus.ready,
          cells: collection.cells,
          fromCache: collection.fromCache,
          cachedAt: collection.cachedAt,
          areas: areas,
          year: collection.year ?? state.year,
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
