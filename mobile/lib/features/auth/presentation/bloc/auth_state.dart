part of 'auth_bloc.dart';

enum AuthStatus { unknown, loading, guest, authenticated, failure }

class AuthState {
  const AuthState({this.status = AuthStatus.unknown, this.user, this.error});

  final AuthStatus status;
  final AppUser? user;
  final String? error;

  bool get isLoggedIn => status == AuthStatus.authenticated && user != null;

  AuthState copyWith({AuthStatus? status, AppUser? user, String? error}) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: error,
    );
  }
}
