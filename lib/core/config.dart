/// App-wide configuration.
class AppConfig {
  AppConfig._();

  static const appName = "Aura Women's Fitness Studio";
  static const shortName = 'AWFS';

  /// Backend base URL. Override at build time:
  /// flutter run -d chrome --dart-define=API_BASE_URL=http://host:8080/awfs/api/v1
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080/awfs/api/v1',
  );
}
