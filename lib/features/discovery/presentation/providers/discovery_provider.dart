import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/logger.dart';
import '../../data/discovery_repository.dart';
// import '../../discovery/data/discovery_repository.dart';
// import '../../discovery/domain/rider_model.dart';
// import '../../../core/utils/logger.dart';
import '../../domain/rider_model.dart';

// ── Discovered Peers Provider ─────────────────────────────────────────────
/// Maintains the list of discovered (but not yet connected) peers.
class DiscoveredPeersNotifier extends StateNotifier<List<RiderModel>> {
  DiscoveredPeersNotifier() : super([]) {
    _init();
  }

  final _repo = DiscoveryRepository.instance;
  StreamSubscription? _foundSub;
  StreamSubscription? _lostSub;

  void _init() {
    _foundSub = _repo.onPeerFound.listen((rider) {
      // Add peer if not already in list
      if (!state.any((r) => r.id == rider.id)) {
        state = [...state, rider];
        appLogger.i('Peer added to discovered list: ${rider.name}');
      }
    });

    _lostSub = _repo.onPeerLost.listen((id) {
      state = state.where((r) => r.id != id).toList();
      appLogger.i('Peer removed from discovered list: $id');
    });
  }

  /// Start scanning for nearby riders.
  Future<void> startDiscovery(String riderName) async {
    state = []; // Clear previous results
    await _repo.startDiscovery(riderName);
  }

  /// Stop scanning.
  Future<void> stopDiscovery() async {
    await _repo.stopDiscovery();
  }

  /// Connect to a specific discovered peer.
  Future<void> connectTo(String endpointId) async {
    await _repo.connectToPeer(endpointId);
  }

  @override
  void dispose() {
    _foundSub?.cancel();
    _lostSub?.cancel();
    super.dispose();
  }
}

final discoveredPeersProvider =
    StateNotifierProvider<DiscoveredPeersNotifier, List<RiderModel>>(
  (ref) => DiscoveredPeersNotifier(),
);

// ── Discovery Status Provider ─────────────────────────────────────────────
enum DiscoveryStatus { idle, scanning, error }

final discoveryStatusProvider = StateProvider<DiscoveryStatus>(
  (ref) => DiscoveryStatus.idle,
);

// ── Local Rider Name Provider ─────────────────────────────────────────────
/// The name this device shows to other riders.
final localRiderNameProvider = StateProvider<String>(
  (ref) => 'Rider ${DateTime.now().millisecondsSinceEpoch % 1000}',
);
