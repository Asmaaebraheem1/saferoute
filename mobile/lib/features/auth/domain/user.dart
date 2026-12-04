class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.locale,
    this.transportMode = 'car',
    this.ageBand = '25-34',
    this.homeAreaId,
  });

  final int id;
  final String email;
  final String displayName;
  final String role;
  final String locale;
  final String transportMode;
  final String ageBand;
  final int? homeAreaId;

  bool get isAdmin => role == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as int,
      email: json['email'] as String,
      displayName: json['display_name'] as String,
      role: json['role'] as String? ?? 'driver',
      locale: json['locale'] as String? ?? 'en',
      transportMode: json['transport_mode'] as String? ?? 'car',
      ageBand: json['age_band'] as String? ?? '25-34',
      homeAreaId: json['home_area_id'] as int?,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
  });

  final AppUser user;
  final String accessToken;
  final String refreshToken;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      user: AppUser.fromJson((json['user'] as Map).cast<String, dynamic>()),
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
    );
  }
}
