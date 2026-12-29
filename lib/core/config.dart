/// App settings that come from the build command, never from code edits.
///
/// Sample data (default):   flutter run
/// Live Laravel API:        flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// With no API address the app runs fully on the built-in sample backend.
  static const useSample = apiBaseUrl == '';

  /// Web client id of the Google project that Laravel checks the token with.
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// Address used when a member copies a link to a post.
  static const shareBaseUrl = String.fromEnvironment('SHARE_BASE_URL', defaultValue: 'https://sutro.example.com');

  static const maxVideoBytes = 1024 * 1024 * 1024; // 1 GB
  static const uploadChunkBytes = 4 * 1024 * 1024; // 4 MB per request
  static const chatPollSeconds = 4;

  // Google's public test ad units. Replace with real ones at release:
  // --dart-define=AD_UNIT_ANDROID=... --dart-define=AD_UNIT_IOS=...
  static const adUnitAndroid = String.fromEnvironment('AD_UNIT_ANDROID', defaultValue: 'ca-app-pub-3940256099942544/2247696110');
  static const adUnitIos = String.fromEnvironment('AD_UNIT_IOS', defaultValue: 'ca-app-pub-3940256099942544/3986624511');
}
