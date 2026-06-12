import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/logger.dart';
import '../../../discovery/domain/rider_model.dart';
import '../../data/session_repository.dart';
import '../../domain/session_model.dart';
// import '../../session/data/session_repository.dart';
// import '../../session/domain/session_model.dart';
// import '../../discovery/domain/rider_model.dart';
// import '../../../core/utils/logger.dart';

// ── Session Provider ──────────────────────────────────────────────────────
class SessionNotifier extends StateNotifier<SessionModel> {
  SessionNotifier() : super(const SessionModel()) {
    _init();
  }

  final _repo = SessionRepository.instance;
  StreamSubscription? _sessionSub;

  void _init() {
    _sessionSub = _repo.sessionStream.listen(
      (session) {
        state = session;
        appLogger.d('Session state updated: ${session.status}');
      },
      onError: (e) => appLogger.e('Session stream error', error: e),
    );
  }

  /// Initialize the session with local rider info.
  void initSession(String riderName, String riderId) {
    final localRider = RiderModel(
      id:        riderId,
      name:      riderName,
      ipAddress: '',
    );
    _repo.init(localRider);
  }

  /// Create a new group — this device becomes Group Owner.
  Future<void> createGroup() async {
    await _repo.createGroup();
  }

  /// Join an existing group by Group Owner's IP.
  Future<void> joinGroup(String groupOwnerIp) async {
    await _repo.joinGroup(groupOwnerIp);
  }

  /// Leave the current session.
  Future<void> leaveSession() async {
    await _repo.leaveSession();
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    super.dispose();
  }
}

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionModel>(
  (ref) => SessionNotifier(),
);

// ── Convenience Derived Providers ─────────────────────────────────────────

/// Is the local device the Group Owner?
final isGroupOwnerProvider = Provider<bool>(
  (ref) => ref.watch(sessionProvider).isLocalGroupOwner,
);

/// List of connected riders (excluding self).
final connectedRidersProvider = Provider<List<RiderModel>>(
  (ref) => ref.watch(sessionProvider).riders,
);

/// Total rider count (including self).
final totalRiderCountProvider = Provider<int>(
  (ref) => ref.watch(sessionProvider).totalRiders,
);

/// Current session status.
final sessionStatusProvider = Provider<SessionStatus>(
  (ref) => ref.watch(sessionProvider).status,
);
