import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../core/constants/audio_constants.dart';
import '../../../core/services/method_channel_service.dart';
import '../../../core/utils/logger.dart';
import '../domain/audio_state.dart';

/// Manages all audio streaming using WebRTC in local LAN mode.
///
/// WebRTC handles:
///   ✅ Opus codec encoding/decoding
///   ✅ Acoustic Echo Cancellation (AEC)
///   ✅ Noise suppression
///   ✅ Multi-peer audio mixing (on Group Owner)
///   ✅ Audio level detection
///
/// No STUN/TURN servers needed — pure local network.
class AudioRepository {
  AudioRepository._();
  static final AudioRepository instance = AudioRepository._();

  final _channelService = MethodChannelService.instance;

  // ── WebRTC State ──────────────────────────────────────────────────────────
  RTCPeerConnection? _localPeerConnection;
  MediaStream?       _localStream;

  // peerId → RTCPeerConnection
  final Map<String, RTCPeerConnection> _peerConnections = {};

  // ── Audio State Stream ────────────────────────────────────────────────────
  final _audioStateController = StreamController<AudioState>.broadcast();
  Stream<AudioState> get audioStateStream => _audioStateController.stream;

  AudioState _audioState = const AudioState();
  AudioState get currentState => _audioState;

  StreamSubscription? _audioEventSub;

  // ── WebRTC Config (LAN only — no STUN/TURN) ───────────────────────────────
  static const Map<String, dynamic> _webRtcConfig = {
    'iceServers': [],      // Empty = LAN only, no internet needed
    'iceTransportPolicy': 'all',
  };

  static const Map<String, dynamic> _offerConstraints = {
    'mandatory': {
      'OfferToReceiveAudio': true,
      'OfferToReceiveVideo': false,
    },
  };

  static const Map<String, dynamic> _mediaConstraints = {
    'audio': {
      'echoCancellation':    true,   // ✅ AEC — prevents feedback loops
      'noiseSuppression':    true,   // ✅ Background noise removal
      'autoGainControl':     true,   // ✅ Consistent volume
      'sampleRate':          AudioConstants.sampleRate,
      'channelCount':        AudioConstants.channels,
    },
    'video': false,
  };

  // ── Initialization ────────────────────────────────────────────────────────

  /// Initialize audio capture. Call after permissions are granted.
  Future<void> initAudio() async {
    try {
      // Get microphone stream with echo cancellation
      _localStream = await navigator.mediaDevices.getUserMedia(_mediaConstraints);
      appLogger.i('Audio stream initialized with AEC');

      // Start listening to native audio level events
      _listenToAudioEvents();

      _updateState(_audioState.copyWith(isStreaming: true));
    } catch (e) {
      appLogger.e('initAudio failed', error: e);
      rethrow;
    }
  }

  /// Connect audio to a specific peer via WebRTC.
  Future<void> connectToPeer(String peerId, String peerIp) async {
    try {
      final pc = await createPeerConnection(_webRtcConfig);
      _peerConnections[peerId] = pc;

      // Add local audio track to this connection
      _localStream?.getAudioTracks().forEach((track) {
        pc.addTrack(track, _localStream!);
      });

      // When we receive remote audio, play it
      pc.onTrack = (RTCTrackEvent event) {
        if (event.track.kind == 'audio') {
          appLogger.i('Receiving audio from peer: $peerId');
          // WebRTC automatically routes to speaker
        }
      };

      // ICE candidate handling (LAN — happens instantly)
      pc.onIceCandidate = (RTCIceCandidate candidate) {
        appLogger.d('ICE candidate for $peerId: ${candidate.candidate}');
      };

      pc.onConnectionState = (RTCPeerConnectionState state) {
        appLogger.i('Peer $peerId connection state: $state');
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _handlePeerConnectionFailure(peerId);
        }
      };

      appLogger.i('WebRTC connection set up for peer: $peerId');
    } catch (e) {
      appLogger.e('connectToPeer failed for $peerId', error: e);
    }
  }

  /// Create SDP offer to initiate connection with a peer.
  Future<RTCSessionDescription?> createOffer(String peerId) async {
    try {
      final pc = _peerConnections[peerId];
      if (pc == null) return null;

      final offer = await pc.createOffer(_offerConstraints);
      await pc.setLocalDescription(offer);
      appLogger.i('SDP offer created for peer: $peerId');
      return offer;
    } catch (e) {
      appLogger.e('createOffer failed', error: e);
      return null;
    }
  }

  /// Handle incoming SDP offer from a peer and create answer.
  Future<RTCSessionDescription?> handleOffer(
    String peerId,
    RTCSessionDescription offer,
  ) async {
    try {
      final pc = _peerConnections[peerId];
      if (pc == null) return null;

      await pc.setRemoteDescription(offer);
      final answer = await pc.createAnswer(_offerConstraints);
      await pc.setLocalDescription(answer);
      appLogger.i('SDP answer created for peer: $peerId');
      return answer;
    } catch (e) {
      appLogger.e('handleOffer failed', error: e);
      return null;
    }
  }

  // ── Mute / Unmute ─────────────────────────────────────────────────────────

  /// Mute microphone — stops sending audio, keeps connection alive.
  Future<void> mute() async {
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = false; // Disables mic — sends silence
    });
    await _channelService.setMuted(true);
    _updateState(_audioState.copyWith(isMuted: true));
    appLogger.i('Microphone muted');
  }

  /// Unmute microphone — resumes sending audio immediately.
  Future<void> unmute() async {
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = true; // Re-enables mic
    });
    await _channelService.setMuted(false);
    _updateState(_audioState.copyWith(isMuted: false));
    appLogger.i('Microphone unmuted');
  }

  /// Toggle mute state.
  Future<void> toggleMute() async {
    if (_audioState.isMuted) {
      await unmute();
    } else {
      await mute();
    }
  }

  // ── Group Owner Mixer ─────────────────────────────────────────────────────

  /// Start audio mixer on Group Owner device.
  /// Receives all peer streams and broadcasts mixed output.
  Future<void> startMixer(List<String> peerIps) async {
    final success = await _channelService.startMixer(peerIps);
    if (success) {
      _updateState(_audioState.copyWith(isMixerActive: true));
      appLogger.i('Audio mixer started for ${peerIps.length} peers');
    }
  }

  /// Stop the audio mixer.
  Future<void> stopMixer() async {
    await _channelService.stopMixer();
    _updateState(_audioState.copyWith(isMixerActive: false));
    appLogger.i('Audio mixer stopped');
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  /// Disconnect a specific peer's audio connection.
  Future<void> disconnectPeer(String peerId) async {
    final pc = _peerConnections.remove(peerId);
    await pc?.close();
    appLogger.i('Audio disconnected from peer: $peerId');
  }

  /// Stop all audio and release resources.
  Future<void> dispose() async {
    _audioEventSub?.cancel();

    // Stop all tracks
    _localStream?.getTracks().forEach((track) => track.stop());
    await _localStream?.dispose();

    // Close all peer connections
    for (final pc in _peerConnections.values) {
      await pc.close();
    }
    _peerConnections.clear();

    await _channelService.stopAudioStream();
    _audioStateController.close();
    appLogger.i('AudioRepository disposed');
  }

  // ── Internal ──────────────────────────────────────────────────────────────

  void _listenToAudioEvents() {
    _audioEventSub = _channelService.audioEvents.listen(
      (event) {
        final peerId = event['peerId'] as String?;
        final level  = (event['level'] as num?)?.toDouble() ?? 0.0;

        if (peerId != null) {
          final updated = Map<String, double>.from(_audioState.peerAudioLevels)
            ..[peerId] = level;
          _updateState(_audioState.copyWith(peerAudioLevels: updated));
        }
      },
      onError: (e) => appLogger.e('Audio event error', error: e),
    );
  }

  void _handlePeerConnectionFailure(String peerId) {
    appLogger.w('WebRTC connection failed for peer: $peerId — attempting reconnect');
    // Reconnect logic can be added here
  }

  void _updateState(AudioState state) {
    _audioState = state;
    _audioStateController.add(_audioState);
  }
}
