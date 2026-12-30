import 'package:flutter/foundation.dart';

/// Build-time configuration flags.
///
/// Production builds should pass `--dart-define=DEMO_MODE=false`.
/// For a backend on this computer, add `--dart-define=API_BASE_URL=http://localhost:4000`.
abstract final class AppConfig {
  static const bool demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: true);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://shed-backend.vercel.app',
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

/// Firebase identifiers, passed with `--dart-define-from-file=firebase.json`.
///
/// These ship inside every app build and are not secrets. Service account keys
/// are secret and must never be added here.
abstract final class FirebaseConfig {
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String apiKey = kIsWeb
      ? String.fromEnvironment('FIREBASE_WEB_API_KEY')
      : String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  static const String appId = kIsWeb
      ? String.fromEnvironment('FIREBASE_WEB_APP_ID')
      : String.fromEnvironment('FIREBASE_ANDROID_APP_ID');

  /// The *Web* OAuth client ID. Android needs it too, to get an ID token.
  static const String googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// Public key for browser notifications. Empty = no notifications on web.
  static const String webVapidKey = String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');

  static const bool isConfigured = projectId != '' &&
      messagingSenderId != '' &&
      apiKey != '' &&
      appId != '' &&
      (kIsWeb || googleWebClientId != '');
}
