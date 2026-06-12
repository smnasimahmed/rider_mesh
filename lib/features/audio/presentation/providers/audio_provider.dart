import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/audio_constants.dart';
import '../../../../core/utils/logger.dart';
// import '../../audio/data/audio_repository.dart';
// import '../../audio/domain/audio_state.dart';
// import '../../../core/constants/audio_constants.dart';
// import '../../../core/utils/logger.dart';
import '../../data/audio_repository.dart';
import '../../domain/audio_state.dart';

// ── Audio Provider ────────────────────────────────────────────────────────
class AudioNotifier extends StateNotifier<AudioState> {
  AudioNotifier() : super(const AudioState()) {
    _init();
  }

  final _repo = AudioRepository.instance;
  StreamSubscription? _audioSub;

  void _init() {
    _audioSub = _repo.audioStateStream.listen(
      (audioState) {
        state = audioState;
      },
      onError: (e) => appLogger.e('Audio state stream error', error: e),
    );
  }

  /// Initialize audio capture (call after permissions granted).
  Future<void> initAudio() async {
    await _repo.initAudio();
  }

  /// Toggle mute/unmute.
  Future<void> toggleMute() async {
    await _repo.toggleMute();
    appLogger.i('Mute toggled → ${state.isMuted ? "MUTED" : "LIVE"}');
  }

  /// Explicitly mute.
  Future<void> mute() async => await _repo.mute();

  /// Explicitly unmute.
  Future<void> unmute() async => await _repo.unmute();

  /// Connect audio to a peer (WebRTC).
  Future<void> connectPeer(String peerId, String peerIp) async {
    await _repo.connectToPeer(peerId, peerIp);
  }

  /// Disconnect a peer's audio.
  Future<void> disconnectPeer(String peerId) async {
    await _repo.disconnectPeer(peerId);
  }

  /// Start mixer (Group Owner only).
  Future<void> startMixer(List<String> peerIps) async {
    await _repo.startMixer(peerIps);
  }

  @override
  void dispose() {
    _audioSub?.cancel();
    _repo.dispose();
    super.dispose();
  }
}

final audioProvider =
    StateNotifierProvider<AudioNotifier, AudioState>(
  (ref) => AudioNotifier(),
);

// ── Derived Audio Providers ───────────────────────────────────────────────

/// Is local mic muted?
final isMutedProvider = Provider<bool>(
  (ref) => ref.watch(audioProvider).isMuted,
);

/// Is audio streaming active?
final isStreamingProvider = Provider<bool>(
  (ref) => ref.watch(audioProvider).isStreaming,
);

/// Audio level for a specific peer — used for speaking indicators.
/// Only rebuilds widgets watching this specific peer's level.
final peerAudioLevelProvider = Provider.family<double, String>(
  (ref, peerId) {
    final levels = ref.watch(audioProvider).peerAudioLevels;
    return levels[peerId] ?? 0.0;
  },
);

/// Is a specific peer currently speaking?
final isPeerSpeakingProvider = Provider.family<bool, String>(
  (ref, peerId) {
    final level = ref.watch(peerAudioLevelProvider(peerId));
    return level > AudioConstants.speakingThreshold;
  },
);
