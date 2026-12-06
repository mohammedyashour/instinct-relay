import 'dart:async';

import 'package:flutter_nearby_connections/flutter_nearby_connections.dart';

import 'nearby_transport.dart';

/// Real transport over flutter_nearby_connections (Google Nearby
/// Connections on Android: Bluetooth + direct Wi-Fi, no internet, no
/// server). Android only supports real devices, not emulators.
///
/// Android permissions the manifest needs (Backend owns it):
/// - Android 12+: BLUETOOTH_SCAN, BLUETOOTH_ADVERTISE, BLUETOOTH_CONNECT
/// - Android 13+: NEARBY_WIFI_DEVICES
/// - Android 11 and older: ACCESS_FINE_LOCATION
/// Runtime requests happen in the UI via permission_handler.
class NearbyConnectionsTransport implements NearbyTransport {
  NearbyConnectionsTransport({String? deviceName})
    : _service = NearbyService(),
      _deviceName = deviceName ?? 'relay';

  static const _serviceType = 'relay-games';

  final NearbyService _service;
  final String _deviceName;

  final _peersCtrl = StreamController<List<NearbyPeer>>.broadcast();
  final _msgCtrl = StreamController<NearbyMessage>.broadcast();
  final Map<String, NearbyPeer> _peers = {};

  StreamSubscription<dynamic>? _stateSub;
  StreamSubscription<dynamic>? _dataSub;
  bool _hosting = false;
  bool _running = false;

  @override
  Stream<List<NearbyPeer>> get peers => _peersCtrl.stream;

  @override
  Stream<NearbyMessage> get messages => _msgCtrl.stream;

  NearbyPeerState _map(SessionState s) => switch (s) {
    SessionState.connected => NearbyPeerState.connected,
    SessionState.connecting => NearbyPeerState.connecting,
    SessionState.notConnected => NearbyPeerState.found,
  };

  @override
  Future<void> start({required bool hosting}) async {
    _hosting = hosting;
    await _service.init(
      serviceType: _serviceType,
      deviceName: _deviceName,
      strategy: Strategy.P2P_POINT_TO_POINT,
      callback: (isRunning) {
        _running = isRunning;
      },
    );
    _stateSub = _service.stateChangedSubscription(
      callback: (List devices) {
        final seen = <String>{};
        for (final d in devices.cast<Device>()) {
          seen.add(d.deviceId);
          _peers[d.deviceId] = NearbyPeer(
            id: d.deviceId,
            name: d.deviceName,
            state: _map(d.state),
          );
        }
        // peers that vanished from the update are lost
        for (final id in _peers.keys.toList()) {
          if (!seen.contains(id)) {
            _peers[id] = NearbyPeer(
              id: id,
              name: _peers[id]!.name,
              state: NearbyPeerState.lost,
            );
          }
        }
        _peersCtrl.add(List.unmodifiable(_peers.values));
      },
    );
    _dataSub = _service.dataReceivedSubscription(
      callback: (dynamic data) {
        if (data is! Map) return;
        final from = data['senderDeviceId'] ?? data['deviceId'] ?? '';
        final text = data['message']?.toString() ?? '';
        if (text.isEmpty) return;
        _msgCtrl.add(
          NearbyMessage(fromId: from.toString(), text: text),
        );
      },
    );
    if (_hosting) {
      await _service.startAdvertisingPeer();
    } else {
      await _service.startBrowsingForPeers();
    }
  }

  @override
  Future<void> invite(String peerId) async {
    await _service.invitePeer(deviceID: peerId, deviceName: _peers[peerId]?.name);
  }

  @override
  Future<void> send(String peerId, String message) async {
    await _service.sendMessage(peerId, message);
  }

  @override
  Future<void> stop() async {
    await _stateSub?.cancel();
    await _dataSub?.cancel();
    _stateSub = null;
    _dataSub = null;
    if (_hosting) {
      await _service.stopAdvertisingPeer();
    } else {
      await _service.stopBrowsingForPeers();
    }
    _peers.clear();
    _peersCtrl.add(const []);
    _running = false;
  }
}
