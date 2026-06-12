import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/session/domain/session_model.dart';
import '../../features/session/presentation/providers/session_provider.dart';
import '../theme/app_theme.dart';

class ConnectionStatusBar extends ConsumerWidget {
  const ConnectionStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status      = ref.watch(sessionStatusProvider);
    final riderCount  = ref.watch(totalRiderCountProvider);
    final isGO        = ref.watch(isGroupOwnerProvider);

    final (color, label, icon) = switch (status) {
      SessionStatus.idle        => (AppTheme.mutedColor,  'Not Connected',  Icons.wifi_off),
      SessionStatus.forming     => (AppTheme.warning,     'Connecting...',  Icons.sync),
      SessionStatus.active      => (AppTheme.primary,     '$riderCount Rider${riderCount == 1 ? '' : 's'} Connected', Icons.wifi),
      SessionStatus.reconnecting => (AppTheme.warning,    'Reconnecting...', Icons.sync_problem),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppTheme.surfaceCard,
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (isGO && status == SessionStatus.active) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppTheme.primary, width: 0.5),
              ),
              child: const Text(
                'HOST',
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
          const Spacer(),
          if (status == SessionStatus.forming ||
              status == SessionStatus.reconnecting)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AppTheme.warning),
              ),
            ),
        ],
      ),
    );
  }
}
