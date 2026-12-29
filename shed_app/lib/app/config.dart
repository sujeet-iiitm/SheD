/// Build-time configuration flags.
///
/// Production builds should pass `--dart-define=DEMO_MODE=false`
/// and `--dart-define=API_BASE_URL=https://api.your-domain.in`.
abstract final class AppConfig {
  static const bool demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: true);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4000',
  );

  // Sherghati town centre defaults (overridden by PlatformSettings from server)
  static const double defaultCenterLat = 24.56167;
  static const double defaultCenterLng = 84.79528;
  static const double defaultRadiusKm = 6.0;
  static const double defaultRoadFactor = 1.3;

  // OpenStreetMap tile URL for development; swap to a commercial provider in production
  static const String mapTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String mapUserAgent = 'com.shed.shed_app';
}

