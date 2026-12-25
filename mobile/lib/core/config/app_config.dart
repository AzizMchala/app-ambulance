/// Configuration injectée au build via `--dart-define-from-file`.
abstract final class AppConfig {
  static const String environment = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8082');

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  /// Identifiant OAuth de l'application iOS (console Google). Sans lui, le bouton Google est masqué sur iPhone.
  static const String googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  /// Clé MapTiler (`config/secrets.local.json`, ignoré par Git). Sans elle, la carte utilise OpenStreetMap.
  static const String mapTilerKey = String.fromEnvironment('MAPTILER_KEY');

  static bool get isProduction => environment == 'prod';

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 15);
}
