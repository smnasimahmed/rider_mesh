import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class RiderAvatar extends StatelessWidget {
  const RiderAvatar({
    super.key,
    required this.name,
    this.isSpeaking = false,
    this.isMuted    = false,
    this.size       = 48,
  });

  final String name;
  final bool   isSpeaking;
  final bool   isMuted;
  final double size;

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color get _avatarColor {
    // Deterministic color based on name
    final colors = [
      const Color(0xFF6C63FF),
      const Color(0xFFFF6584),
      const Color(0xFF43B89C),
      const Color(0xFFFFB347),
      const Color(0xFF4FC3F7),
      const Color(0xFFBA68C8),
    ];
    final index = name.codeUnits.fold(0, (a, b) => a + b) % colors.length;
    return colors[index];
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Speaking glow ring
        if (isSpeaking)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size + 8,
            height: size + 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.speakingGlow.withOpacity(0.6),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
              border: Border.all(color: AppTheme.speakingGlow, width: 2.5),
              borderRadius: BorderRadius.circular((size + 8) / 2),
            ),
          ),

        // Avatar circle
        Container(
          width: size,
          height: size,
          margin: isSpeaking ? const EdgeInsets.all(4) : EdgeInsets.zero,
          decoration: BoxDecoration(
            color: _avatarColor,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              _initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // Muted indicator
        if (isMuted)
          Positioned(
            bottom: isSpeaking ? 2 : 0,
            right:  isSpeaking ? 2 : 0,
            child: Container(
              width: size * 0.32,
              height: size * 0.32,
              decoration: const BoxDecoration(
                color: AppTheme.error,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.mic_off,
                color: Colors.white,
                size: size * 0.18,
              ),
            ),
          ),
      ],
    );
  }
}
