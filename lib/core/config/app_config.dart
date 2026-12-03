/// Build-time configuration for development and production environments.
///
/// Values are supplied with Flutter's --dart-define option and are compiled
/// into the app. Do not put private credentials here.
class AppConfig {
  const AppConfig._();

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const String displayName = String.fromEnvironment(
    'APP_DISPLAY_NAME',
    defaultValue: 'Менеджер гарантій і покупок (DEV)',
  );

  static const bool enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: true,
  );
}
