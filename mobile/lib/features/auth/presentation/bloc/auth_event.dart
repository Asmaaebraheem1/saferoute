part of 'auth_bloc.dart';

abstract class AuthEvent {
  const AuthEvent();
}

class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({required this.email, required this.password});

  final String email;
  final String password;
}

class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.email,
    required this.password,
    required this.displayName,
    this.locale = 'ar',
    this.transportMode = 'car',
    this.ageBand = '25-34',
  });

  final String email;
  final String password;
  final String displayName;
  final String locale;
  final String transportMode;
  final String ageBand;
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

class AuthProfileUpdated extends AuthEvent {
  const AuthProfileUpdated({
    this.displayName,
    this.locale,
    this.transportMode,
    this.ageBand,
  });

  final String? displayName;
  final String? locale;
  final String? transportMode;
  final String? ageBand;
}
