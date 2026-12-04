import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saferoute/core/network/api_exception.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:saferoute/features/auth/data/auth_repository.dart';
import 'package:saferoute/features/auth/domain/user.dart';
import 'package:saferoute/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthRepository repository;
  late Preferences preferences;

  const user = AppUser(
    id: 1,
    email: 'a@b.com',
    displayName: 'Sara',
    role: 'driver',
    locale: 'ar',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await Preferences.create();
    repository = MockAuthRepository();
    when(() => repository.preferences).thenReturn(preferences);
  });

  group('AuthBloc', () {
    blocTest<AuthBloc, AuthState>(
      'a guest without tokens stays a guest',
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(const AuthStarted()),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.guest),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'login success authenticates the user',
      build: () {
        when(
          () => repository.login(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer(
          (_) async => const AuthSession(
            user: user,
            accessToken: 'a',
            refreshToken: 'r',
          ),
        );
        return AuthBloc(repository);
      },
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: 'a@b.com', password: 'secret'),
      ),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.loading),
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.authenticated)
            .having((s) => s.user?.displayName, 'user', 'Sara'),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'login failure surfaces the message',
      build: () {
        when(
          () => repository.login(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenThrow(
          const ApiException(
            code: 'invalid_credentials',
            message: 'bad login',
            statusCode: 401,
          ),
        );
        return AuthBloc(repository);
      },
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: 'a@b.com', password: 'nope'),
      ),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.loading),
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.failure),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'logout clears the session',
      build: () {
        when(() => repository.logout()).thenAnswer((_) async {});
        return AuthBloc(repository);
      },
      act: (bloc) => bloc.add(const AuthLogoutRequested()),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.guest),
      ],
    );
  });
}
