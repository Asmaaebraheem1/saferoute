part of 'predict_bloc.dart';

enum PredictStatus { idle, loading, ready, failure }

class PredictState extends Equatable {
  const PredictState({
    this.status = PredictStatus.idle,
    this.prediction,
    this.bestTime,
    this.error,
    this.explaining = false,
    this.aiText,
  });

  final PredictStatus status;
  final Prediction? prediction;
  final BestTime? bestTime;
  final Object? error;
  final bool explaining;
  final String? aiText;

  PredictState copyWith({
    PredictStatus? status,
    Prediction? prediction,
    BestTime? bestTime,
    Object? error,
    bool? explaining,
    String? aiText,
  }) {
    return PredictState(
      status: status ?? this.status,
      prediction: prediction ?? this.prediction,
      bestTime: bestTime ?? this.bestTime,
      error: error,
      explaining: explaining ?? this.explaining,
      aiText: aiText ?? this.aiText,
    );
  }

  @override
  List<Object?> get props => [
        status,
        prediction,
        bestTime,
        error,
        explaining,
        aiText,
      ];
}
