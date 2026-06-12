import 'package:equatable/equatable.dart';

class AudioState extends Equatable {
  const AudioState({
    this.isMuted        = false,
    this.isStreaming    = false,
    this.isMixerActive  = false,
    this.localAudioLevel = 0.0,
    this.peerAudioLevels = const {},
  });

  final bool isMuted;
  final bool isStreaming;
  final bool isMixerActive;
  final double localAudioLevel;

  /// Map of peerId → audio level (0.0–1.0)
  final Map<String, double> peerAudioLevels;

  AudioState copyWith({
    bool? isMuted,
    bool? isStreaming,
    bool? isMixerActive,
    double? localAudioLevel,
    Map<String, double>? peerAudioLevels,
  }) {
    return AudioState(
      isMuted:          isMuted          ?? this.isMuted,
      isStreaming:      isStreaming      ?? this.isStreaming,
      isMixerActive:    isMixerActive    ?? this.isMixerActive,
      localAudioLevel:  localAudioLevel  ?? this.localAudioLevel,
      peerAudioLevels:  peerAudioLevels  ?? this.peerAudioLevels,
    );
  }

  @override
  List<Object?> get props =>
      [isMuted, isStreaming, isMixerActive, localAudioLevel, peerAudioLevels];
}
