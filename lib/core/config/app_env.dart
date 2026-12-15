/// Build-time environment for Firebase and future remote configs.
///
/// ```bash
/// flutter run --dart-define=APP_ENV=staging
/// flutter run --dart-define=APP_ENV=prod --dart-define=FIREBASE_CONFIGURED=true
/// ```
enum AppEnvironment { staging, prod }

abstract final class AppEnv {
  /// `staging` (default) or `prod`.
  static const String raw = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'staging',
  );

  static AppEnvironment get current =>
      raw == 'prod' ? AppEnvironment.prod : AppEnvironment.staging;

  static bool get isStaging => current == AppEnvironment.staging;

  static bool get isProd => current == AppEnvironment.prod;

  /// Set to `true` only after Firebase options + native config files exist
  /// for [current]. Until then Firebase bootstrap is a no-op and the app
  /// keeps using local/dummy repositories.
  static const bool firebaseConfigured = bool.fromEnvironment(
    'FIREBASE_CONFIGURED',
    defaultValue: false,
  );
}
