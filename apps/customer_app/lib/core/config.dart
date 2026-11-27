/// Build-time configuration: `--dart-define=API_BASE_URL=...`.
abstract final class AppConfig {
  /// The Android emulator reaches the development machine at 10.0.2.2.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1');
}
