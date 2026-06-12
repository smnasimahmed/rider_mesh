import 'package:equatable/equatable.dart';
import '../../discovery/domain/rider_model.dart';

enum SessionStatus {
  idle,        // not in any session
  forming,     // setting up group
  active,      // session live, audio flowing
  reconnecting // GO dropped, electing new GO
}

class SessionModel extends Equatable {
  const SessionModel({
    this.status = SessionStatus.idle,
    this.localRider,
    this.groupOwner,
    this.riders = const [],
    this.groupOwnerIp,
    this.localIp,
    this.isLocalGroupOwner = false,
  });

  final SessionStatus status;
  final RiderModel? localRider;   // this device's own rider info
  final RiderModel? groupOwner;   // who is the GO
  final List<RiderModel> riders;  // all connected peers (excluding self)
  final String? groupOwnerIp;
  final String? localIp;
  final bool isLocalGroupOwner;

  int get totalRiders => riders.length + 1; // +1 for self

  SessionModel copyWith({
    SessionStatus? status,
    RiderModel? localRider,
    RiderModel? groupOwner,
    List<RiderModel>? riders,
    String? groupOwnerIp,
    String? localIp,
    bool? isLocalGroupOwner,
  }) {
    return SessionModel(
      status:             status             ?? this.status,
      localRider:         localRider         ?? this.localRider,
      groupOwner:         groupOwner         ?? this.groupOwner,
      riders:             riders             ?? this.riders,
      groupOwnerIp:       groupOwnerIp       ?? this.groupOwnerIp,
      localIp:            localIp            ?? this.localIp,
      isLocalGroupOwner:  isLocalGroupOwner  ?? this.isLocalGroupOwner,
    );
  }

  @override
  List<Object?> get props => [
        status, localRider, groupOwner, riders,
        groupOwnerIp, localIp, isLocalGroupOwner
      ];
}
