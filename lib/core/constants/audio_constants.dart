class AudioConstants {
  AudioConstants._();

  static const int    sampleRate      = 16000;   // 16kHz — optimized for voice
  static const int    channels        = 1;        // mono — saves bandwidth
  static const int    bitrate         = 16000;    // 16kbps Opus
  static const int    frameSizeMs     = 20;       // 20ms frames — low latency
  static const double speakingThreshold = 0.02;  // level to show speaking indicator
  static const int    audioLevelUpdateMs = 100;  // how often to update level UI
  static const int    jitterBufferMs  = 40;       // jitter buffer size
}
