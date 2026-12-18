part of 'predict_bloc.dart';

abstract class PredictEvent extends Equatable {
  const PredictEvent();

  @override
  List<Object?> get props => [];
}

class PredictRequested extends PredictEvent {
  const PredictRequested({
    this.lat,
    this.lng,
    this.cellId,
    this.areaId,
    required this.hour,
    required this.dayOfWeek,
    this.month = 1,
    this.transportMode = 'car',
    this.ageBand = '25-34',
    // Null means "not known": the server reads the forecast for these three instead.
    this.lightConditions,
    this.weatherConditions,
    this.roadSurfaceConditions,
    this.speedLimit,
  });

  final double? lat;
  final double? lng;
  final String? cellId;
  final int? areaId;
  final int hour;
  final int dayOfWeek;
  final int month;
  final String transportMode;
  final String ageBand;
  final String? lightConditions;
  final String? weatherConditions;
  final String? roadSurfaceConditions;
  final int? speedLimit;

  @override
  List<Object?> get props => [
        lat,
        lng,
        cellId,
        areaId,
        hour,
        dayOfWeek,
        transportMode,
      ];
}

class BestTimeRequested extends PredictEvent {
  const BestTimeRequested({
    required this.lat,
    required this.lng,
    required this.date,
    this.transportMode = 'car',
  });

  final double lat;
  final double lng;
  final String date;
  final String transportMode;

  @override
  List<Object?> get props => [lat, lng, date, transportMode];
}

class ExplanationRequested extends PredictEvent {
  const ExplanationRequested({
    required this.locale,
    required this.hour,
    required this.dayOfWeek,
  });

  final String locale;
  final int hour;
  final int dayOfWeek;

  @override
  List<Object?> get props => [locale, hour, dayOfWeek];
}
