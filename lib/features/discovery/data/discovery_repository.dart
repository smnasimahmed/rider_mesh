import 'dart:async';
import 'dart:typed_data';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:uuid/uuid.dart';
import '../../discovery/domain/rider_model.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/logger.dart';

/// Handles peer discovery and initial connection using Google Nearby Connections.
/// Once devices are on the same Wi-Fi Direct group, audio uses native UDP.
class DiscoveryRepository {
  DiscoveryRepository._();
  static final DiscoveryRepository instance = DiscoveryRepository._();

  final _nearby = Nearby();
  final _uuid   = const Uuid();

  String? _localEndpointId;
  String  _localName = 'Rider';

  // ── Streams ───────────────────────────────────────────────────────────────
  final _peerFoundController     = StreamController<RiderModel>.broadcast();
  final _peerLostController      = StreamController<String>.broadcast();
  final _peerConnectedController = StreamController<RiderModel>.broadcast();
  final _peerDisconnectedController = StreamController<String>.broadcast();

  Stream<RiderModel> get onPeerFound        => _peerFoundController.stream;
  Stream<String>     get onPeerLost         => _peerLostController.stream;
  Stream<RiderModel> get onPeerConnected    => _peerConnectedController.stream;
  Stream<String>     get onPeerDisconnected => _peerDisconnectedController.stream;

  // ── Discovery ─────────────────────────────────────────────────────────────

  /// Start advertising this device (others can find us) and
  /// simultaneously discover nearby peers.
  Future<void> startDiscovery(String riderName) async {
    _localName       = riderName;
    _localEndpointId = _uuid.v4().substring(0, 8).toUpperCase();

    try {
      // Advertise so others find us
      await _nearby.startAdvertising(
        _localName,
        Strategy.P2P_CLUSTER,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult:    _onConnectionResult,
        onDisconnected:        _onDisconnected,
        serviceId: AppConstants.serviceId,
      );

      // Discover others at the same time
      await _nearby.startDiscovery(
        _localName,
        Strategy.P2P_CLUSTER,
        onEndpointFound: (id, name, serviceId) {
          appLogger.i('Peer found: $name ($id)');
          _peerFoundController.add(
            RiderModel(id: id, name: name, ipAddress: ''),
          );
        },
        onEndpointLost: (id) {
          appLogger.i('Peer lost: $id');
          if (id != null) _peerLostController.add(id);
        },
        serviceId: AppConstants.serviceId,
      );

      appLogger.i('Discovery started as: $_localName [$_localEndpointId]');
    } catch (e) {
      appLogger.e('startDiscovery failed', error: e);
      rethrow;
    }
  }

  /// Connect to a discovered peer by their endpoint ID.
  Future<void> connectToPeer(String endpointId) async {
    try {
      await _nearby.requestConnection(
        _localName,
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult:    _onConnectionResult,
        onDisconnected:        _onDisconnected,
      );
      appLogger.i('Connection requested to: $endpointId');
    } catch (e) {
      appLogger.e('connectToPeer failed', error: e);
      rethrow;
    }
  }

  /// Stop all discovery and advertising.
  Future<void> stopDiscovery() async {
    await _nearby.stopAdvertising();
    await _nearby.stopDiscovery();
    appLogger.i('Discovery stopped');
  }

  /// Disconnect from all peers and stop everything.
  Future<void> stopAll() async {
    await stopDiscovery();
    await _nearby.stopAllEndpoints();
    appLogger.i('All endpoints stopped');
  }

  // ── Internal Callbacks ────────────────────────────────────────────────────

  void _onConnectionInitiated(String endpointId, ConnectionInfo info) {
    appLogger.i('Connection initiated with ${info.endpointName} ($endpointId)');
    // Auto-accept all connections within our service
    _nearby.acceptConnection(
      endpointId,
      onPayLoadRecieved: (endpointId, payload) {
        // Payload handling — used for exchanging IP addresses
        _handlePayload(endpointId, payload);
      },
    );
  }

  void _onConnectionResult(String endpointId, Status status) {
    if (status == Status.CONNECTED) {
      appLogger.i('Connected to: $endpointId');
      _peerConnectedController.add(
        RiderModel(id: endpointId, name: endpointId, ipAddress: ''),
      );
    } else {
      appLogger.w('Connection failed to: $endpointId → $status');
    }
  }

  void _onDisconnected(String endpointId) {
    appLogger.i('Disconnected from: $endpointId');
    _peerDisconnectedController.add(endpointId);
  }

  void _handlePayload(String endpointId, Payload payload) {
    // IP address exchange happens here after connection
    if (payload.type == PayloadType.BYTES && payload.bytes != null) {
      final data = String.fromCharCodes(payload.bytes!);
      appLogger.d('Payload from $endpointId: $data');
      // Parsed by session repository to get peer IP
    }
  }

  /// Send local IP address to a connected peer.
  Future<void> sendLocalIp(String endpointId, String localIp) async {
    await _nearby.sendBytesPayload(
      endpointId,
      Uint8List.fromList('IP:$localIp'.codeUnits),
    );
  }

  // ── Dispose ───────────────────────────────────────────────────────────────
  void dispose() {
    _peerFoundController.close();
    _peerLostController.close();
    _peerConnectedController.close();
    _peerDisconnectedController.close();
  }
}
