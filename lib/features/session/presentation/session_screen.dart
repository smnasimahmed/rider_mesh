import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/session_provider.dart';
import '../../audio/presentation/providers/audio_provider.dart';
import '../../audio/presentation/widgets/mute_button.dart';
import '../../audio/presentation/widgets/rider_audio_tile.dart';
import '../../../core/services/background_service.dart';
import '../../../shared/widgets/connection_status_bar.dart';
import '../../../shared/theme/app_theme.dart';

class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key});

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {

  @override
  void initState() {
    super.initState();
    // Initialize audio after screen is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(audioProvider.notifier).initAudio();
    });
  }

  Future<void> _leaveSession() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard,
        title: const Text('Leave Session?',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text(
          'You will be disconnected from all riders.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(sessionProvider.notifier).leaveSession();
      await BackgroundServiceManager.instance.stop();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final riders      = ref.watch(connectedRidersProvider);
    final session     = ref.watch(sessionProvider);
    final totalCount  = ref.watch(totalRiderCountProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveSession();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rider Mesh'),
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              icon: const Icon(Icons.exit_to_app, color: AppTheme.error),
              onPressed: _leaveSession,
              tooltip: 'Leave Session',
            ),
          ],
        ),
        body: Column(
          children: [
            // ── Status Bar ────────────────────────────────────────────────
            const ConnectionStatusBar(),

            // ── Rider Count Header ────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Text(
                    'On This Ride',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  _RiderCountBadge(count: totalCount),
                ],
              ),
            ),

            // ── Self tile ─────────────────────────────────────────────────
            if (session.localRider != null)
              _LocalRiderTile(
                name:         session.localRider!.name,
                isGroupOwner: session.isLocalGroupOwner,
              ),

            // ── Connected riders list ─────────────────────────────────────
            Expanded(
              child: riders.isEmpty
                  ? const _WaitingForRiders()
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 120),
                      itemCount: riders.length,
                      itemBuilder: (context, index) {
                        return RiderAudioTile(rider: riders[index]);
                      },
                    ),
            ),
          ],
        ),

        // ── Floating Mute Button ──────────────────────────────────────────
        bottomNavigationBar: _BottomMuteBar(),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────

class _RiderCountBadge extends StatelessWidget {
  const _RiderCountBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_outline,
              color: AppTheme.primary, size: 14),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: const TextStyle(
              color: AppTheme.primary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalRiderTile extends ConsumerWidget {
  const _LocalRiderTile({
    required this.name,
    required this.isGroupOwner,
  });

  final String name;
  final bool isGroupOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMuted = ref.watch(isMutedProvider);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primary, width: 1.5),
            ),
            child: const Icon(Icons.person, color: AppTheme.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$name (You)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (isGroupOwner) ...[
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
                  isMuted ? 'Muted' : 'Live',
                  style: TextStyle(
                    color: isMuted
                        ? AppTheme.mutedColor
                        : AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            color: isMuted ? AppTheme.mutedColor : AppTheme.primary,
            size: 22,
          ),
        ],
      ),
    );
  }
}

class _WaitingForRiders extends StatelessWidget {
  const _WaitingForRiders();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.group_add_outlined,
            color: AppTheme.textSecondary,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            'Waiting for riders to join...',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Other riders need to discover\nand connect to your group',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomMuteBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMuted = ref.watch(isMutedProvider);

    return Container(
      height: 110,
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MuteButton(),
              const SizedBox(height: 6),
              Text(
                isMuted ? 'Tap to unmute' : 'Tap to mute',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
