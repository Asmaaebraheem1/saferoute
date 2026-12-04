part of 'map_bloc.dart';

abstract class MapEvent extends Equatable {
  const MapEvent();

  @override
  List<Object?> get props => [];
}

class MapStarted extends MapEvent {
  const MapStarted();
}

class MapYearChanged extends MapEvent {
  const MapYearChanged(this.year);

  final int? year;

  @override
  List<Object?> get props => [year];
}

class MapAreaFiltered extends MapEvent {
  const MapAreaFiltered(this.areaId);

  final int? areaId;

  @override
  List<Object?> get props => [areaId];
}

class MapCellSelected extends MapEvent {
  const MapCellSelected(this.cellId);

  final String? cellId;

  @override
  List<Object?> get props => [cellId];
}
