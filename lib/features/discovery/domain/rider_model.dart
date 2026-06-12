import 'package:equatable/equatable.dart';

enum RiderStatus { discovering, connecting, connected, disconnected }

class RiderModel extends Equatable {
  const RiderModel({
    required this.id,
    required this.name,
    required this.ipAddress,
    this.status = RiderStatus.discovering,
    this.isGroupOwner = false,
    this.isMuted = false,
    this.isSpeaking = false,
    this.audioLevel = 0.0,
  });

  final String id;
  final String name;
  final String ipAddress;
  final RiderStatus status;
  final bool isGroupOwner;
  final bool isMuted;
  final bool isSpeaking;
  final double audioLevel; // 0.0 – 1.0

  RiderModel copyWith({
    String? id,
    String? name,
    String? ipAddress,
    RiderStatus? status,
    bool? isGroupOwner,
    bool? isMuted,
    bool? isSpeaking,
    double? audioLevel,
  }) {
    return RiderModel(
      id:           id           ?? this.id,
      name:         name         ?? this.name,
      ipAddress:    ipAddress    ?? this.ipAddress,
      status:       status       ?? this.status,
      isGroupOwner: isGroupOwner ?? this.isGroupOwner,
      isMuted:      isMuted      ?? this.isMuted,
      isSpeaking:   isSpeaking   ?? this.isSpeaking,
      audioLevel:   audioLevel   ?? this.audioLevel,
    );
  }

  factory RiderModel.fromMap(Map<dynamic, dynamic> map) {
    return RiderModel(
      id:        map['peerId']   as String? ?? '',
      name:      map['peerName'] as String? ?? 'Unknown Rider',
      ipAddress: map['peerIp']   as String? ?? '',
    );
  }

  @override
  List<Object?> get props =>
      [id, name, ipAddress, status, isGroupOwner, isMuted, isSpeaking, audioLevel];

  @override
  String toString() =>
      'RiderModel(id: $id, name: $name, ip: $ipAddress, status: $status, GO: $isGroupOwner)';
}
