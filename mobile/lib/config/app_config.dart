/// Application-wide configuration constants.
class AppConfig {
  AppConfig._();

  // ── API ──────────────────────────────────────────────────
  /// Backend base URL (change for production)
  static const String apiBaseUrl = 'http://10.40.9.240:3000/api'; // Physical device
  // static const String apiBaseUrl = 'http://10.0.2.2:3000/api'; // Android emulator
  // static const String apiBaseUrl = 'http://localhost:3000/api'; // iOS simulator
  // static const String apiBaseUrl = 'https://your-domain.com/api'; // Production

  // ── Face Recognition ─────────────────────────────────────
  static const double faceMatchThreshold = 0.8;
  static const int minEnrollImages = 3;
  static const int maxEnrollImages = 5;

  // ── GPS ───────────────────────────────────────────────────
  static const double officeLatitude = -6.2585597;
  static const double officeLongitude = 106.8681712;
  static const double maxRadiusMeters = 100.0;

  // ── Liveness ──────────────────────────────────────────────
  static const double blinkThreshold = 0.3; // Eye open probability below this = blink
  static const double smileThreshold = 0.7; // Smile probability above this = smile
  static const double headTurnThreshold = 20.0; // Head Y angle above this = turn
  static const int livenessTimeoutSeconds = 30;
  static const int minFramesPerChallenge = 3; // Consecutive frames to confirm

  // ── General ───────────────────────────────────────────────
  static const int imageQuality = 85; // JPEG quality for upload
  static const int maxImageSizeMB = 10;
}