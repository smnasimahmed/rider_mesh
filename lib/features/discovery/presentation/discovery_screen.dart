import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'providers/discovery_provider.dart';
import '../../session/presentation/providers/session_provider.dart';
import '../../session/presentation/session_screen.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../core/services/background_service.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/rider_avatar.dart';

class DiscoveryScreen extends ConsumerStatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  ConsumerState<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends ConsumerState<DiscoveryScreen> {
  final _nameController = TextEditingController();
  final _uuid = const Uuid();
  bool _permissionsGranted = false;

  @override
  void initState() {
    super.initState();
    BackgroundServiceManager.instance.init();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final granted = await PermissionHelper.requestAll();
    if (mounted) {
      setState(() => _permissionsGranted = granted);
    }
  }

  Future<void> _startDiscovery() async {
    if (!_permissionsGranted) {
      await _checkPermissions();
      return;
    }

    final name = _nameController.text.trim().isEmpty
        ? 'Rider ${DateTime.now().millisecondsSinceEpoch % 999}'
        : _nameController.text.trim();

    ref.read(localRiderNameProvider.notifier).state = name;
    ref.read(discoveryStatusProvider.notifier).state = DiscoveryStatus.scanning;

    await ref.read(discoveredPeersProvider.notifier).startDiscovery(name);
  }

  Future<void> _createGroup() async {
    final name   = ref.read(localRiderNameProvider);
    final riderId = _uuid.v4().substring(0, 8).toUpperCase();

    ref.read(sessionProvider.notifier).initSession(name, riderId);
    await ref.read(sessionProvider.notifier).createGroup();
    await BackgroundServiceManager.instance.start();

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const SessionScreen()),
      );
    }
  }

  Future<void> _joinPeer(String endpointId) async {
    await ref.read(discoveredPeersProvider.notifier).connectTo(endpointId);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final peers         = ref.watch(discoveredPeersProvider);
    final status        = ref.watch(discoveryStatusProvider);
    final isScanning    = status == DiscoveryStatus.scanning;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rider Mesh'),
        actions: [
          if (isScanning)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(AppTheme.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Permission warning ────────────────────────────────────────
            if (!_permissionsGranted)
              _PermissionBanner(onGrant: _checkPermissions),

            // ── Name input ────────────────────────────────────────────────
            Text(
              'Your Rider Name',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                hintText: 'e.g. Nasim, Road Leader...',
                prefixIcon: Icon(Icons.person_outline, color: AppTheme.primary),
              ),
              style: const TextStyle(color: AppTheme.textPrimary),
              textCapitalization: TextCapitalization.words,
            ),

            const SizedBox(height: 20),

            // ── Action buttons ────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _permissionsGranted ? _createGroup : null,
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text('Create Group'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _permissionsGranted && !isScanning
                        ? _startDiscovery
                        : null,
                    icon: Icon(
                      isScanning ? Icons.stop : Icons.search,
                      size: 18,
                    ),
                    label: Text(isScanning ? 'Scanning...' : 'Find Riders'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // ── Nearby riders list ────────────────────────────────────────
            Row(
              children: [
                Text(
                  'Nearby Riders',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(width: 8),
                if (peers.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${peers.length}',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            Expanded(
              child: peers.isEmpty
                  ? _EmptyPeersState(isScanning: isScanning)
                  : ListView.builder(
                      itemCount: peers.length,
                      itemBuilder: (context, index) {
                        final peer = peers[index];
                        return _PeerTile(
                          name: peer.name,
                          onJoin: () => _joinPeer(peer.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onGrant});
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warning, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppTheme.warning, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Permissions needed for discovery and audio',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppTheme.warning),
            ),
          ),
          TextButton(
            onPressed: onGrant,
            child: const Text('Grant'),
          ),
        ],
      ),
    );
  }
}

class _PeerTile extends StatelessWidget {
  const _PeerTile({required this.name, required this.onJoin});
  final String name;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          RiderAvatar(name: name, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: Theme.of(context).textTheme.titleMedium),
                const Text('Available to join',
                    style: TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onJoin,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(72, 36),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }
}

class _EmptyPeersState extends StatelessWidget {
  const _EmptyPeersState({required this.isScanning});
  final bool isScanning;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isScanning ? Icons.radar : Icons.group_outlined,
            color: AppTheme.textSecondary,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            isScanning
                ? 'Scanning for nearby riders...'
                : 'No riders found yet',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (!isScanning) ...[
            const SizedBox(height: 8),
            const Text(
              'Tap "Find Riders" to start scanning\nor "Create Group" to host a session',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
