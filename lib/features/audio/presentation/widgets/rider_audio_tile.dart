import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/audio_provider.dart';
import '../../../../features/discovery/domain/rider_model.dart';
import '../../../../shared/widgets/rider_avatar.dart';
import '../../../../shared/theme/app_theme.dart';

/// Shows one rider's status: name, speaking indicator, mute state.
class RiderAudioTile extends ConsumerWidget {
  const RiderAudioTile({
    super.key,
    required this.rider,
  });

  final RiderModel rider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Uses .family provider — only rebuilds this tile when THIS rider's level changes
    final isSpeaking = ref.watch(isPeerSpeakingProvider(rider.id));
    final audioLevel = ref.watch(peerAudioLevelProvider(rider.id));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isSpeaking
            ? AppTheme.surfaceLight
            : AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSpeaking
              ? AppTheme.speakingGlow.withOpacity(0.5)
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          // Avatar with speaking ring
          RiderAvatar(
            name:       rider.name,
            isSpeaking: isSpeaking,
            isMuted:    rider.isMuted,
            size:       48,
          ),

          const SizedBox(width: 14),

          // Name + status
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      rider.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (rider.isGroupOwner) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'HOST',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  rider.isMuted
                      ? 'Muted'
                      : isSpeaking
                          ? 'Speaking...'
                          : 'Connected',
                  style: TextStyle(
                    color: rider.isMuted
                        ? AppTheme.mutedColor
                        : isSpeaking
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: isSpeaking ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),

          // Audio level bar
          if (!rider.isMuted)
            _AudioLevelBar(level: audioLevel),

          // Mute icon
          if (rider.isMuted)
            const Icon(
              Icons.mic_off_rounded,
              color: AppTheme.mutedColor,
              size: 20,
            ),
        ],
      ),
    );
  }
}

/// Small vertical bar showing real-time audio level.
class _AudioLevelBar extends StatelessWidget {
  const _AudioLevelBar({required this.level});

  final double level;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 32,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(4, (i) {
          final barHeight = (level * 32 * ((i + 1) / 4)).clamp(3.0, 32.0);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            width: 3,
            height: barHeight,
            decoration: BoxDecoration(
              color: level > 0.02
                  ? AppTheme.primary
                  : AppTheme.mutedColor.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
