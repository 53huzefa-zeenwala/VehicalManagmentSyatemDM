import 'package:package_info_plus/package_info_plus.dart';

/// Build-time settings, passed with `--dart-define-from-file=dart_defines/<app>.json` (D-055).
/// The real files are git-ignored because the repository is public.
abstract final class AppConfig {
  /// Server origin, e.g. `https://<server>:8445` (no `/api/v1`).
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Sentry project key for crash reports (D-060); empty = reporting off.
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Sentry environment name, so test builds can be told apart from the phones in use.
  static const String sentryEnvironment = String.fromEnvironment('SENTRY_ENVIRONMENT', defaultValue: 'production');

  static String _appVersion = '0.0.0';

  /// The installed version ("1.0.3", the `version:` in the app's pubspec), sent as `X-App-Version`. The server
  /// blocks versions below the minimum an admin set (D-058) and shows it in error logs. Read once by
  /// [loadAppVersion] at start-up.
  static String get appVersion => _appVersion;

  static Future<void> loadAppVersion() async => _appVersion = (await PackageInfo.fromPlatform()).version;

  static bool get isConfigured => apiBaseUrl.trim().isNotEmpty;

  /// The server origin without a trailing slash.
  static Uri get origin {
    final uri = Uri.parse(apiBaseUrl.trim());
    return uri.replace(path: uri.path.endsWith('/') ? uri.path.substring(0, uri.path.length - 1) : uri.path);
  }
}
