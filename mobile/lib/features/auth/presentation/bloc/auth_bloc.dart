import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/domain/user.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository) : super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoginRequested>(_onLogin);
    on<AuthRegisterRequested>(_onRegister);
    on<AuthLogoutRequested>(_onLogout);
    on<AuthProfileUpdated>(_onProfileUpdated);
  }

  final AuthRepository _repository;

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    if (!_repository.preferences.isLoggedIn) {
      emit(state.copyWith(status: AuthStatus.guest));
      return;
    }
    emit(state.copyWith(status: AuthStatus.loading));
    try {
      final user = await _repository.me();
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          error: null,
        ),
      );
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          status: error.isUnauthorized ? AuthStatus.guest : AuthStatus.failure,
          error: error.message,
        ),
      );
    }
  }

  Future<void> _onLogin(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, error: null));
    try {
      final session = await _repository.login(
        email: event.email,
        password: event.password,
      );
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: session.user,
          error: null,
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(status: AuthStatus.failure, error: error.message));
    }
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, error: null));
    try {
      final session = await _repository.register(
        email: event.email,
        password: event.password,
        displayName: event.displayName,
        locale: event.locale,
        transportMode: event.transportMode,
        ageBand: event.ageBand,
      );
      emit(
        state.copyWith(status: AuthStatus.authenticated, user: session.user),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(status: AuthStatus.failure, error: error.message));
    }
  }

  Future<void> _onLogout(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _repository.logout();
    emit(const AuthState(status: AuthStatus.guest));
  }

  Future<void> _onProfileUpdated(
    AuthProfileUpdated event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final user = await _repository.updateProfile(
        displayName: event.displayName,
        locale: event.locale,
        transportMode: event.transportMode,
        ageBand: event.ageBand,
      );
      emit(
        state.copyWith(
          user: user,
          status: AuthStatus.authenticated,
          error: null,
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(error: error.message));
    }
  }
}
