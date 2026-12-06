import 'dart:async';

import 'package:flutter/foundation.dart';

import 'nearby_transport.dart';
import 'xo_logic.dart';

/// A 1:1 XO match over a NearbyTransport link. Host is X and starts; guest
/// is O. Protocol is plain text so any transport can carry it:
///   xo:hi:<name>     handshake, sent once on connect
///   xo:move:<0-8>    a move
///   xo:restart       ask for / accept a new round (both sides reset)
///   xo:quit          the peer left
/// Unknown or out-of-turn messages are ignored, never crash.
class XoNearbySession extends ChangeNotifier {
  XoNearbySession({
    required this.transport,
    required this.peerId,
    required this.isHost,
    this.peerName = '',
  });

  final NearbyTransport transport;
  final String peerId;
  final bool isHost;
  String peerName;

  final game = XoGame();
  StreamSubscription<NearbyMessage>? _sub;
  bool peerQuit = false;

  String get myMark => isHost ? 'X' : 'O';
  String get peerMark => isHost ? 'O' : 'X';

  /// Whose mark is on the move: X always starts.
  String get turnMark {
    final x = game.board.where((c) => c == 'X').length;
    final o = game.board.where((c) => c == 'O').length;
    return x == o ? 'X' : 'O';
  }

  bool get myTurn => game.winner == XoWinner.none && turnMark == myMark;

  String get statusText {
    if (peerQuit) return 'الخصم غادر';
    switch (game.winner) {
      case XoWinner.x:
        return myMark == 'X' ? 'ربحت!' : 'خسرت';
      case XoWinner.o:
        return myMark == 'O' ? 'ربحت!' : 'خسرت';
      case XoWinner.draw:
        return 'تعادل';
      case XoWinner.none:
        return myTurn ? 'دورك' : 'دور الخصم...';
    }
  }

  Future<void> begin() async {
    _sub = transport.messages.listen(_onMessage);
    await transport.send(peerId, 'xo:hi:');
  }

  /// Local tap on cell [i]. True when the move was legal and sent.
  Future<bool> playLocal(int i) async {
    if (peerQuit || !myTurn) return false;
    if (!game.play(i, myMark)) return false;
    await transport.send(peerId, 'xo:move:$i');
    notifyListeners();
    return true;
  }

  Future<void> restart() async {
    if (peerQuit) return;
    _reset();
    await transport.send(peerId, 'xo:restart');
  }

  Future<void> leave() async {
    try {
      await transport.send(peerId, 'xo:quit');
    } finally {
      await close();
    }
  }

  void _reset() {
    for (var i = 0; i < 9; i++) {
      game.board[i] = '';
    }
    notifyListeners();
  }

  void _onMessage(NearbyMessage m) {
    if (m.fromId != peerId) return;
    final t = m.text;
    if (t.startsWith('xo:hi:')) {
      peerName = t.substring(6);
      notifyListeners();
      return;
    }
    if (t == 'xo:quit') {
      peerQuit = true;
      notifyListeners();
      return;
    }
    if (t == 'xo:restart') {
      _reset();
      return;
    }
    if (t.startsWith('xo:move:')) {
      final i = int.tryParse(t.substring(8));
      if (i == null) return;
      // accept only a legal peer move on the peer's turn
      if (game.winner != XoWinner.none || turnMark != peerMark) return;
      if (game.play(i, peerMark)) notifyListeners();
    }
  }

  Future<void> close() async {
    await _sub?.cancel();
    _sub = null;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
