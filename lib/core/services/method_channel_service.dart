import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../utils/logger.dart';

/// Central service for all Method Channel communication with native code.
/// 
/// Flutter ↔ Native bridge for:
///   - Network control (Wi-Fi Direct group management)
///   - Audio control (mic start/stop, volume)
class MethodChannelService {
  MethodChannelService._();

  static final MethodChannelService instance = MethodChannelService._();

  // ── Channels ──────────────────────────────────────────────────────────────
  static const _networkChannel = MethodChannel(AppConstants.networkChannel);
  static const _audioChannel   = MethodChannel(AppConstants.audioChannel);

  // ── Event Channels (streams from native to Flutter) ───────────────────────
  static const _peerEventChannel =
      EventChannel(AppConstants.peerEventChannel);
  static const _audioEventChannel =
      EventChannel(AppConstants.audioEventChannel);

  // ── Network Methods ───────────────────────────────────────────────────────

  /// Start Wi-Fi Direct group. This device becomes the Group Owner (GO).
  Future<bool> startGroup() async {
    try {
      final result = await _networkChannel.invokeMethod<bool>('startGroup');
      appLogger.i('startGroup → $result');
      return result ?? false;
    } on PlatformException catch (e) {
      appLogger.e('startGroup failed', error: e);
      return false;
    }
  }

  /// Join an existing Wi-Fi Direct group as a peer.
  Future<bool> joinGroup(String groupOwnerAddress) async {
    try {
      final result = await _networkChannel.invokeMethod<bool>(
        'joinGroup',
        {'address': groupOwnerAddress},
      );
      appLogger.i('joinGroup → $result');
      return result ?? false;
    } on PlatformException catch (e) {
      appLogger.e('joinGroup failed', error: e);
      return false;
    }
  }

  /// Disconnect from current group.
  Future<void> disconnectGroup() async {
    try {
      await _networkChannel.invokeMethod('disconnectGroup');
      appLogger.i('disconnectGroup called');
    } on PlatformException catch (e) {
      appLogger.e('disconnectGroup failed', error: e);
    }
  }

  /// Get my local IP address within the current group.
  Future<String?> getLocalIpAddress() async {
    try {
      return await _networkChannel.invokeMethod<String>('getLocalIp');
    } on PlatformException catch (e) {
      appLogger.e('getLocalIp failed', error: e);
      return null;
    }
  }

  // ── Audio Methods ─────────────────────────────────────────────────────────

  /// Start capturing microphone and streaming to Group Owner.
  Future<bool> startAudioStream(String groupOwnerIp) async {
    try {
      final result = await _audioChannel.invokeMethod<bool>(
        'startStream',
        {'groupOwnerIp': groupOwnerIp},
      );
      appLogger.i('startAudioStream → $result');
      return result ?? false;
    } on PlatformException catch (e) {
      appLogger.e('startAudioStream failed', error: e);
      return false;
    }
  }

  /// Stop mic capture and close audio stream.
  Future<void> stopAudioStream() async {
    try {
      await _audioChannel.invokeMethod('stopStream');
      appLogger.i('stopAudioStream called');
    } on PlatformException catch (e) {
      appLogger.e('stopAudioStream failed', error: e);
    }
  }

  /// Mute or unmute microphone without stopping the stream.
  Future<void> setMuted(bool muted) async {
    try {
      await _audioChannel.invokeMethod('setMuted', {'muted': muted});
      appLogger.i('setMuted → $muted');
    } on PlatformException catch (e) {
      appLogger.e('setMuted failed', error: e);
    }
  }

  /// Start the audio mixer on Group Owner device.
  Future<bool> startMixer(List<String> peerIps) async {
    try {
      final result = await _audioChannel.invokeMethod<bool>(
        'startMixer',
        {'peerIps': peerIps},
      );
      appLogger.i('startMixer → $result');
      return result ?? false;
    } on PlatformException catch (e) {
      appLogger.e('startMixer failed', error: e);
      return false;
    }
  }

  /// Stop the audio mixer on Group Owner device.
  Future<void> stopMixer() async {
    try {
      await _audioChannel.invokeMethod('stopMixer');
    } on PlatformException catch (e) {
      appLogger.e('stopMixer failed', error: e);
    }
  }

  // ── Event Streams ─────────────────────────────────────────────────────────

  /// Stream of peer connection/disconnection events from native layer.
  /// Each event is a Map with keys: 'type', 'peerId', 'peerIp', 'peerName'
  Stream<Map<dynamic, dynamic>> get peerEvents {
    return _peerEventChannel
        .receiveBroadcastStream()
        .cast<Map<dynamic, dynamic>>();
  }

  /// Stream of audio level events from native layer.
  /// Each event is a Map with keys: 'peerId', 'level' (double 0.0–1.0)
  Stream<Map<dynamic, dynamic>> get audioEvents {
    return _audioEventChannel
        .receiveBroadcastStream()
        .cast<Map<dynamic, dynamic>>();
  }
}
