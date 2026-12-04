/// Build-time configuration. Override with:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5000/api/v1`
class AppConfig {
  const AppConfig._();

  static const String appName = 'SafeRoute';
  static const String version = '1.0.0';

  /// Android emulator reaches the host machine through 10.0.2.2.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000/api/v1',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);

  static const String defaultLocale = 'ar';
  static const List<String> supportedLocales = ['en', 'ar'];

  /// Bands documented in the API meta endpoint.
  static const double cautionAt = 35;
  static const double dangerAt = 65;
}
