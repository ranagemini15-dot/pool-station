/// Environment configuration injected via `--dart-define`.
///
/// Example (override for local dev/emulator):
/// ```bash
/// flutter run \
///   --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1 \
///   --dart-define=TENANT_ID=11111111-1111-1111-1111-111111111111
/// ```
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://pool.rananugraha.online/api/v1',
  );

  static const String tenantId = String.fromEnvironment(
    'TENANT_ID',
    defaultValue: '11111111-1111-1111-1111-111111111111',
  );

  static const String platform = 'MOBILE';
}
