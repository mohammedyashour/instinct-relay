import 'dart:async';

/// Nearby multiplayer transport abstraction. The real adapter talks to
/// flutter_nearby_connections (Google Nearby Connections on Android:
/// Bluetooth + hotspot, no internet, no server). LoopbackTransport pairs two
/// instances in-process for tests. Swapping the adapter changes nothing in
/// the game code.

enum NearbyPeerState { found, connecting, connected, lost }

class NearbyPeer {
  const NearbyPeer({
    required this.id,
    required this.name,
    required this.state,
  });

  final String id;
  final String name;
  final NearbyPeerState state;
}

class NearbyMessage {
  const NearbyMessage({required this.fromId, required this.text});

  final String fromId;
  final String text;
}

abstract class NearbyTransport {
  /// Start as host (advertising) or guest (browsing).
  Future<void> start({required bool hosting});

  /// Ask a discovered peer to connect.
  Future<void> invite(String peerId);

  /// Send a text message to a connected peer.
  Future<void> send(String peerId, String message);

  /// Stop advertising/browsing and drop the session.
  Future<void> stop();

  /// Peer list updates (found, connecting, connected, lost).
  Stream<List<NearbyPeer>> get peers;

  /// Incoming messages.
  Stream<NearbyMessage> get messages;
}

/// Two paired in-memory transports for tests and local dev.
/// LoopbackTransport.pair() returns (a, b); what a sends, b receives.
class LoopbackTransport implements NearbyTransport {
  LoopbackTransport._();

  /// Returns a connected pair: messages sent on one arrive on the other.
  static (LoopbackTransport, LoopbackTransport) pair({
    String aId = 'a',
    String bId = 'b',
  }) {
    final a = LoopbackTransport._();
    final b = LoopbackTransport._();
    a._link = b;
    b._link = a;
    a._selfId = aId;
    b._selfId = bId;
    a._peerId = bId;
    b._peerId = aId;
    return (a, b);
  }

  late final LoopbackTransport _link;
  late final String _selfId;
  late final String _peerId;
  bool _started = false;

  final _peersCtrl = StreamController<List<NearbyPeer>>.broadcast();
  final _msgCtrl = StreamController<NearbyMessage>.broadcast();

  @override
  Stream<List<NearbyPeer>> get peers => _peersCtrl.stream;

  @override
  Stream<NearbyMessage> get messages => _msgCtrl.stream;

  @override
  Future<void> start({required bool hosting}) async {
    _started = true;
    _peersCtrl.add([
      NearbyPeer(id: _peerId, name: _peerId, state: NearbyPeerState.connected),
    ]);
    _link._peersCtrl.add([
      NearbyPeer(id: _selfId, name: _selfId, state: NearbyPeerState.connected),
    ]);
  }

  @override
  Future<void> invite(String peerId) async {}

  @override
  Future<void> send(String peerId, String message) async {
    if (!_started) throw StateError('transport not started');
    _link._msgCtrl.add(NearbyMessage(fromId: _selfId, text: message));
  }

  @override
  Future<void> stop() async {
    if (!_started) return;
    _started = false;
    _peersCtrl.add(const []);
    _link._peersCtrl.add(const []);
  }
}
