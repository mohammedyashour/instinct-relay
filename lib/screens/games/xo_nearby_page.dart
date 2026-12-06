import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/nearby_connections_transport.dart';
import '../../services/games/nearby_transport.dart';
import '../../services/games/xo_logic.dart';
import '../../services/games/xo_nearby_session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// XO against a nearby friend over Bluetooth/Nearby Connections. Local P2P
/// only: no internet, no server. Host is X and starts; guest is O.
class XoNearbyPage extends StatefulWidget {
  const XoNearbyPage({super.key, required this.points, NearbyTransport? transport})
    : _injected = transport;

  final GamePoints points;

  /// Test hook: inject a LoopbackTransport instead of the real adapter.
  final NearbyTransport? _injected;

  @override
  State<XoNearbyPage> createState() => _XoNearbyPageState();
}

class _XoNearbyPageState extends State<XoNearbyPage> {
  NearbyTransport? _transport;
  StreamSubscription<List<NearbyPeer>>? _peerSub;

  bool _started = false;
  bool _hosting = false;
  String _note = '';
  List<NearbyPeer> _peers = [];
  XoNearbySession? _session;
  bool _awarded = false;

  @override
  void initState() {
    super.initState();
    // Ask for the whole batch up front on page entry (one system flow),
    // instead of surprising the player on the first host/join tap.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePermissions());
  }

  Future<bool> _ensurePermissions() async {
    final Map<Permission, PermissionStatus> statuses;
    try {
      statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
        Permission.nearbyWifiDevices,
        Permission.locationWhenInUse, // Android 11 and older
      ].request();
    } catch (_) {
      // Plugin-less environments (widget tests, previews): let it through.
      return true;
    }
    final denied = statuses.entries.where((e) => e.value.isDenied).toList();
    if (denied.isEmpty) return true;
    setState(() {
      _note = 'بدنا إذن البلوتوث والأجهزة القريبة حتى نلاقي أصحابك';
    });
    return false;
  }

  Future<void> _start(bool hosting) async {
    if (!await _ensurePermissions()) return;
    final t = widget._injected ?? NearbyConnectionsTransport();
    await t.start(hosting: hosting);
    _peerSub = t.peers.listen((peers) {
      setState(() {
        _peers = peers;
        _watchConnected();
      });
    });
    setState(() {
      _transport = t;
      _started = true;
      _hosting = hosting;
      _note = hosting
          ? 'جاهز! خلي صاحبك يفتح «انضم لصديق» ويلاقيك'
          : 'بدور على أجهزة قريبة...';
    });
  }

  void _watchConnected() {
    if (_session != null) return;
    for (final p in _peers) {
      if (p.state == NearbyPeerState.connected) {
        _beginSession(p);
        break;
      }
    }
  }

  Future<void> _invite(NearbyPeer p) async {
    await _transport?.invite(p.id);
    setState(() => _note = 'بستنى ${p.name} يقبل...');
  }

  Future<void> _beginSession(NearbyPeer p) async {
    final s = XoNearbySession(
      transport: _transport!,
      peerId: p.id,
      isHost: _hosting,
      peerName: p.name,
    );
    await s.begin();
    s.addListener(_onSession);
    setState(() {
      _session = s;
      _awarded = false;
      _note = '';
    });
  }

  void _onSession() {
    final s = _session;
    if (s == null) return;
    if (s.game.winner != XoWinner.none && !_awarded) {
      _awarded = true;
      final me = s.myMark;
      final w = s.game.winner;
      final iWon =
          (w == XoWinner.x && me == 'X') || (w == XoWinner.o && me == 'O');
      if (iWon) {
        widget.points.award(15, 'xo:nearby');
        _showResult(GameOutcome.win, 2, 15);
      } else if (w == XoWinner.draw) {
        widget.points.award(5, 'xo:nearby:draw');
        _showResult(GameOutcome.draw, 1, 5);
      } else {
        _showResult(GameOutcome.loss, 0, 0);
      }
    }
    if (s.game.winner == XoWinner.none && s.game.board.every((c) => c == '')) {
      _awarded = false;
    }
    if (mounted) setState(() {});
  }

  void _showResult(GameOutcome outcome, int stars, int pts) {
    Sfx.instance.play(switch (outcome) {
      GameOutcome.win => 'win',
      GameOutcome.draw => 'draw',
      GameOutcome.loss => 'loss',
    });
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      // No rematch shortcut here: rematching needs the peer handshake.
      showGameResult(
        context,
        outcome: outcome,
        stars: stars,
        points: pts,
        theme: ResultTheme.champion,
      );
    });
  }

  Future<void> _leave() async {
    final s = _session;
    if (s != null) {
      s.removeListener(_onSession);
      await s.leave();
    }
    await _peerSub?.cancel();
    _peerSub = null;
    await _transport?.stop();
    if (mounted) {
      setState(() {
        _session = null;
        _transport = null;
        _started = false;
        _peers = [];
        _note = '';
      });
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onSession);
    _session?.close();
    _peerSub?.cancel();
    _transport?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('إكس أوه مع صديق'),
        actions: [
          if (_started)
            IconButton(
              key: const Key('nearby_leave'),
              tooltip: 'إنهاء الاتصال',
              onPressed: _leave,
              icon: const Icon(Icons.close_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: _session != null
            ? _game(p, _session!)
            : _started
            ? _lobby(p)
            : _setup(p),
      ),
    );
  }

  Widget _setup(RelayPalette p) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        SurfaceCard(
          child: Row(
            children: [
              Icon(Icons.bluetooth_rounded, color: p.emerald, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'العب ضد صديق قريب منك عبر البلوتوث/الاتصال القريب. '
                  'بدون إنترنت وبدون سيرفر — الجهازين بيحكوا مباشرة.',
                  key: const Key('nearby_honesty'),
                  style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('nearby_host'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () => _start(true),
          icon: const Icon(Icons.wifi_tethering_rounded),
          label: const Text('استضافة لعبة (أنت X وتبدأ)'),
        ),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          key: const Key('nearby_join'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () => _start(false),
          icon: const Icon(Icons.search_rounded),
          label: const Text('انضم لصديق (أنت O)'),
        ),
        if (_note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _note,
              key: const Key('nearby_note'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.amber, fontSize: 13),
            ),
          ),
      ],
    );
  }

  Widget _lobby(RelayPalette p) {
    final others = _peers
        .where((e) => e.state != NearbyPeerState.lost)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          _note,
          key: const Key('nearby_lobby_note'),
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        if (others.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: CircularProgressIndicator(color: p.emerald),
            ),
          ),
        for (final peer in others)
          SurfaceCard(
            key: Key('nearby_peer_${peer.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            onTap: peer.state == NearbyPeerState.found
                ? () => _invite(peer)
                : null,
            child: Row(
              children: [
                Icon(
                  peer.state == NearbyPeerState.connected
                      ? Icons.link_rounded
                      : Icons.phone_android_rounded,
                  color: p.emerald,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    peer.name.isEmpty ? peer.id : peer.name,
                    style: TextStyle(color: p.ink, fontSize: 14),
                  ),
                ),
                Text(
                  switch (peer.state) {
                    NearbyPeerState.found => 'اضغط للاتصال',
                    NearbyPeerState.connecting => 'جاري الاتصال...',
                    NearbyPeerState.connected => 'متصل',
                    NearbyPeerState.lost => 'انقطع',
                  },
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _game(RelayPalette p, XoNearbySession s) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SurfaceCard(
          child: Text(
            '${s.statusText} · أنت ${s.myMark}${s.peerName.isEmpty ? '' : ' · ضد ${s.peerName}'}',
            key: const Key('nearby_status'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 1,
          child: SurfaceCard(
            padding: const EdgeInsets.all(10),
            child: GridView.builder(
              key: const Key('nearby_board'),
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
              ),
              itemCount: 9,
              itemBuilder: (context, i) {
                final v = s.game.board[i];
                final win = s.game.winningLine?.contains(i) ?? false;
                return GestureDetector(
                  key: Key('nearby_cell_$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Sfx.instance.play('xo_tap');
                    s.playLocal(i);
                  },
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: win
                          ? p.emerald.withValues(alpha: 0.35)
                          : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.line),
                    ),
                    child: Center(
                      child: Text(
                        v,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: v == 'X' ? p.emerald : p.amber,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (s.game.winner != XoWinner.none && !s.peerQuit)
          FilledButton.icon(
            key: const Key('nearby_restart'),
            onPressed: s.restart,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('جولة جديدة'),
          ),
      ],
    );
  }
}
