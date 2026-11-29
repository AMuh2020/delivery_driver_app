library;

/// Backend host configured at build time via `--dart-define=API_HOST=...`.
/// Defaults to Android emulator localhost (`10.0.2.2:8000`).
const String host = String.fromEnvironment(
  'API_HOST',
  defaultValue: '10.0.2.2:8000',
);

const bool useHttps = bool.fromEnvironment(
  'USE_HTTPS',
  defaultValue: false,
);

String get serverUrl => '${useHttps ? 'https' : 'http'}://$host';

