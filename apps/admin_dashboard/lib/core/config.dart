/// Build-time configuration: `flutter run --dart-define=API_BASE_URL=https://.../api/v1`.
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');
}
