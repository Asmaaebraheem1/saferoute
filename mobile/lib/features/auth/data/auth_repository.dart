import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/preferences.dart';
import '../domain/user.dart';

class AuthRepository {
  AuthRepository({required this.api, required this.preferences});

  final ApiClient api;
  final Preferences preferences;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await api.post(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    return _persist(data as Map<String, dynamic>);
  }

  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
    String locale = 'ar',
    String transportMode = 'car',
    String ageBand = '25-34',
  }) async {
    final data = await api.post(
      '/auth/register',
      body: {
        'email': email,
        'password': password,
        'display_name': displayName,
        'locale': locale,
        'transport_mode': transportMode,
        'age_band': ageBand,
      },
    );
    return _persist(data as Map<String, dynamic>);
  }

  Future<AppUser> me() async {
    final data = await api.get('/auth/me');
    return AppUser.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<AppUser> updateProfile({
    String? displayName,
    String? locale,
    String? transportMode,
    String? ageBand,
  }) async {
    final data = await api.patch(
      '/auth/me',
      body: {
        if (displayName != null) 'display_name': displayName,
        if (locale != null) 'locale': locale,
        if (transportMode != null) 'transport_mode': transportMode,
        if (ageBand != null) 'age_band': ageBand,
      },
    );
    final user = AppUser.fromJson((data as Map).cast<String, dynamic>());
    await preferences.saveUser(
      id: user.id,
      email: user.email,
      displayName: user.displayName,
      role: user.role,
      transportMode: user.transportMode,
      ageBand: user.ageBand,
      homeAreaId: user.homeAreaId,
    );
    return user;
  }

  Future<void> logout() async {
    try {
      await api.post(
        '/auth/logout',
        body: {'refresh_token': preferences.refreshToken},
      );
    } on ApiException {
      // the local session is cleared even when the server cannot be reached
    }
    await preferences.clearTokens();
    api.attachToken(null);
  }

  Future<void> forgotPassword(String email) async {
    await api.post('/auth/forgot-password', body: {'email': email});
  }

  Future<AuthSession> _persist(Map<String, dynamic> json) async {
    final session = AuthSession.fromJson(json);
    await preferences.saveTokens(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
    await preferences.saveUser(
      id: session.user.id,
      email: session.user.email,
      displayName: session.user.displayName,
      role: session.user.role,
      transportMode: session.user.transportMode,
      ageBand: session.user.ageBand,
      homeAreaId: session.user.homeAreaId,
    );
    api.attachToken(session.accessToken);
    return session;
  }
}
