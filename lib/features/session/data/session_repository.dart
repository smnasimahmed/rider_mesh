import 'dart:async';
import '../../../core/services/method_channel_service.dart';
import '../../../core/utils/logger.dart';
import '../../discovery/domain/rider_model.dart';
import '../domain/session_model.dart';

/// Manages the active riding session:
///   - Group Owner election
///   - Peer list management
///   - GO dropout re-election
///   - Session lifecycle
class SessionRepository {
  SessionRepository._();
  static final SessionRepository instance = SessionRepository._();

  final _channelService = MethodChannelService.instance;

  // ── State ─────────────────────────────────────────────────────────────────
  final _sessionController = StreamController<SessionModel>.broadcast();
  Stream<SessionModel> get sessionStream => _sessionController.stream;

  SessionModel _session = const SessionModel();
  SessionModel get currentSession => _session;

  StreamSubscription? _peerEventSub;

  // ── Session Lifecycle ─────────────────────────────────────────────────────

  /// Start listening to native peer events and manage session state.
  void init(RiderModel localRider) {
    _session = _session.copyWith(localRider: localRider);
    _listenToPeerEvents();
    appLogger.i('SessionRepository initialized for: ${localRider.name}');
  }

  /// Create a new group — this device becomes the Group Owner.
  Future<void> createGroup() async {
    _updateSession(_session.copyWith(status: SessionStatus.forming));

    final success = await _channelService.startGroup();
    if (success) {
      final localIp = await _channelService.getLocalIpAddress();
      _updateSession(_session.copyWith(
        status:            SessionStatus.active,
        isLocalGroupOwner: true,
        localIp:           localIp,
        groupOwnerIp:      localIp,
        groupOwner:        _session.localRider?.copyWith(isGroupOwner: true),
      ));
      appLogger.i('Group created. I am the Group Owner. IP: $localIp');
    } else {
      _updateSession(_session.copyWith(status: SessionStatus.idle));
      appLogger.e('Failed to create group');
    }
  }

  /// Join an existing group as a peer.
  Future<void> joinGroup(String groupOwnerIp) async {
    _updateSession(_session.copyWith(status: SessionStatus.forming));

    final success = await _channelService.joinGroup(groupOwnerIp);
    if (success) {
      final localIp = await _channelService.getLocalIpAddress();
      _updateSession(_session.copyWith(
        status:            SessionStatus.active,
        isLocalGroupOwner: false,
        localIp:           localIp,
        groupOwnerIp:      groupOwnerIp,
      ));
      appLogger.i('Joined group. GO IP: $groupOwnerIp, My IP: $localIp');
    } else {
      _updateSession(_session.copyWith(status: SessionStatus.idle));
      appLogger.e('Failed to join group');
    }
  }

  /// Add a newly connected peer to the session.
  void addPeer(RiderModel rider) {
    final updatedRiders = [..._session.riders, rider];
    _updateSession(_session.copyWith(riders: updatedRiders));
    appLogger.i('Peer added: ${rider.name}. Total riders: ${_session.totalRiders}');
  }

  /// Remove a disconnected peer from the session.
  void removePeer(String riderId) {
    final updatedRiders = _session.riders.where((r) => r.id != riderId).toList();
    _updateSession(_session.copyWith(riders: updatedRiders));
    appLogger.i('Peer removed: $riderId');

    // Check if the removed peer was the Group Owner
    if (_session.groupOwner?.id == riderId) {
      _handleGroupOwnerDropout();
    }
  }

  /// Update a peer's mute/speaking state.
  void updatePeerAudioState(String riderId, {bool? isMuted, bool? isSpeaking, double? audioLevel}) {
    final updatedRiders = _session.riders.map((r) {
      if (r.id == riderId) {
        return r.copyWith(
          isMuted:    isMuted     ?? r.isMuted,
          isSpeaking: isSpeaking  ?? r.isSpeaking,
          audioLevel: audioLevel  ?? r.audioLevel,
        );
      }
      return r;
    }).toList();
    _updateSession(_session.copyWith(riders: updatedRiders));
  }

  /// End the current session and disconnect from group.
  Future<void> leaveSession() async {
    await _channelService.disconnectGroup();
    _peerEventSub?.cancel();
    _updateSession(const SessionModel());
    appLogger.i('Session ended');
  }

  // ── Group Owner Re-election ───────────────────────────────────────────────
  /// When GO drops, the peer with the lexicographically smallest ID
  /// becomes the new Group Owner automatically.
  void _handleGroupOwnerDropout() {
    appLogger.w('Group Owner dropped! Starting re-election...');
    _updateSession(_session.copyWith(status: SessionStatus.reconnecting));

    // Collect all rider IDs including self
    final allIds = [
      _session.localRider?.id ?? '',
      ..._session.riders.map((r) => r.id),
    ]..sort();

    final newGoId = allIds.first;
    final isNewGo = newGoId == _session.localRider?.id;

    if (isNewGo) {
      appLogger.i('I am elected as the new Group Owner!');
      createGroup(); // Re-create the group
    } else {
      appLogger.i('New GO elected: $newGoId — waiting to rejoin...');
      // In a real implementation, the new GO broadcasts their IP
      // and others reconnect. Handled via peerEvents stream.
      _updateSession(_session.copyWith(status: SessionStatus.active));
    }
  }

  // ── Native Event Listener ─────────────────────────────────────────────────
  void _listenToPeerEvents() {
    _peerEventSub = _channelService.peerEvents.listen(
      (event) {
        final type = event['type'] as String?;
        switch (type) {
          case 'peer_connected':
            addPeer(RiderModel.fromMap(event));
            break;
          case 'peer_disconnected':
            final id = event['peerId'] as String?;
            if (id != null) removePeer(id);
            break;
          case 'group_owner_changed':
            final newGoIp = event['peerIp'] as String?;
            _updateSession(_session.copyWith(groupOwnerIp: newGoIp));
            break;
        }
      },
      onError: (e) => appLogger.e('Peer event error', error: e),
    );
  }

  // ── Internal ──────────────────────────────────────────────────────────────
  void _updateSession(SessionModel session) {
    _session = session;
    _sessionController.add(_session);
  }

  void dispose() {
    _peerEventSub?.cancel();
    _sessionController.close();
  }
}
