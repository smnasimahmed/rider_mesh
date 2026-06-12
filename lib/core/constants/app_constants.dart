class AppConstants {
  AppConstants._();

  // ── Method Channel Names ──────────────────────────────────────────────────
  static const String networkChannel = 'com.ridermesh/network';
  static const String audioChannel   = 'com.ridermesh/audio';

  // ── Event Channel Names ───────────────────────────────────────────────────
  static const String peerEventChannel  = 'com.ridermesh/peer_events';
  static const String audioEventChannel = 'com.ridermesh/audio_events';

  // ── Nearby Connections ────────────────────────────────────────────────────
  static const String serviceId = 'com.ridermesh.nearby';

  // ── Timeouts ──────────────────────────────────────────────────────────────
  static const int discoveryTimeoutSeconds   = 30;
  static const int connectionTimeoutSeconds  = 15;
  static const int reconnectDelaySeconds     = 3;

  // ── App Info ──────────────────────────────────────────────────────────────
  static const String appName = 'Rider Mesh';
}
