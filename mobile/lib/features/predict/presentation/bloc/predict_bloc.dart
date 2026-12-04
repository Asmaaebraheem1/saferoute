import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../predict/data/predict_repository.dart';
import '../../../predict/domain/prediction.dart';

part 'predict_event.dart';
part 'predict_state.dart';

class PredictBloc extends Bloc<PredictEvent, PredictState> {
  PredictBloc(this._repository) : super(const PredictState()) {
    on<PredictRequested>(_onPredict);
    on<BestTimeRequested>(_onBestTime);
    on<ExplanationRequested>(_onExplain);
  }

  final PredictRepository _repository;

  Future<void> _onPredict(
    PredictRequested event,
    Emitter<PredictState> emit,
  ) async {
    emit(state.copyWith(status: PredictStatus.loading, error: null));
    try {
      final prediction = await _repository.predict(
        lat: event.lat,
        lng: event.lng,
        cellId: event.cellId,
        areaId: event.areaId,
        hour: event.hour,
        dayOfWeek: event.dayOfWeek,
        month: event.month,
        transportMode: event.transportMode,
        ageBand: event.ageBand,
        lightConditions: event.lightConditions,
        weatherConditions: event.weatherConditions,
        roadSurfaceConditions: event.roadSurfaceConditions,
        speedLimit: event.speedLimit,
      );
      emit(
        state.copyWith(
          status: PredictStatus.ready,
          prediction: prediction,
          error: null,
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(status: PredictStatus.failure, error: error));
    }
  }

  Future<void> _onBestTime(
    BestTimeRequested event,
    Emitter<PredictState> emit,
  ) async {
    emit(state.copyWith(status: PredictStatus.loading, error: null));
    try {
      final best = await _repository.bestTime(
        lat: event.lat,
        lng: event.lng,
        date: event.date,
        transportMode: event.transportMode,
      );
      emit(
        state.copyWith(
          status: PredictStatus.ready,
          bestTime: best,
          error: null,
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(status: PredictStatus.failure, error: error));
    }
  }

  Future<void> _onExplain(
    ExplanationRequested event,
    Emitter<PredictState> emit,
  ) async {
    final prediction = state.prediction;
    if (prediction == null) return;
    emit(state.copyWith(explaining: true));
    final text = await _repository.explain(
      predictionId: prediction.predictionId,
      payload: prediction.predictionId == null
          ? {
              if (prediction.lat != null) 'lat': prediction.lat,
              if (prediction.lng != null) 'lng': prediction.lng,
              if (prediction.cellId != null) 'cell_id': prediction.cellId,
              'hour': event.hour,
              'day_of_week': event.dayOfWeek,
            }
          : null,
      locale: event.locale,
    );
    emit(state.copyWith(explaining: false, aiText: text.isEmpty ? null : text));
  }
}
