import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/audio_provider.dart';
import '../../../../shared/theme/app_theme.dart';

/// The main mute/unmute button shown on the session screen.
/// Large, thumb-friendly, clear visual state.
class MuteButton extends ConsumerWidget {
  const MuteButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMuted     = ref.watch(isMutedProvider);
    final isStreaming  = ref.watch(isStreamingProvider);

    return GestureDetector(
      onTap: isStreaming
          ? () => ref.read(audioProvider.notifier).toggleMute()
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isMuted
              ? AppTheme.error.withOpacity(0.15)
              : AppTheme.primary.withOpacity(0.15),
          border: Border.all(
            color: isMuted ? AppTheme.error : AppTheme.primary,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (isMuted ? AppTheme.error : AppTheme.primary)
                  .withOpacity(0.3),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
              color: isMuted ? AppTheme.error : AppTheme.primary,
              size: 32,
            ),
            const SizedBox(height: 4),
            Text(
              isMuted ? 'MUTED' : 'LIVE',
              style: TextStyle(
                color: isMuted ? AppTheme.error : AppTheme.primary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
