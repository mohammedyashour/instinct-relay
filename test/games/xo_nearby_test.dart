import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/nearby_transport.dart';
import 'package:instinct_relay/services/games/xo_logic.dart';
import 'package:instinct_relay/services/games/xo_nearby_session.dart';

Future<(XoNearbySession, XoNearbySession)> _linkedSessions() async {
  final (ta, tb) = LoopbackTransport.pair(aId: 'host', bId: 'guest');
  await ta.start(hosting: true);
  await tb.start(hosting: false);
  final host = XoNearbySession(transport: ta, peerId: 'guest', isHost: true);
  final guest = XoNearbySession(transport: tb, peerId: 'host', isHost: false);
  await host.begin();
  await guest.begin();
  await Future<void>.delayed(Duration.zero);
  return (host, guest);
}

void main() {
  test('host is X and starts; guest cannot move first', () async {
    final (host, guest) = await _linkedSessions();
    expect(host.myMark, 'X');
    expect(guest.myMark, 'O');
    expect(host.myTurn, isTrue);
    expect(guest.myTurn, isFalse);
    expect(await guest.playLocal(4), isFalse);
    expect(guest.game.board[4], '');
  });

  test('moves alternate and reach the peer', () async {
    final (host, guest) = await _linkedSessions();
    expect(await host.playLocal(4), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(guest.game.board[4], 'X');
    expect(guest.myTurn, isTrue);
    expect(await host.playLocal(0), isFalse); // not host's turn anymore
    expect(await guest.playLocal(0), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(host.game.board[0], 'O');
    expect(host.myTurn, isTrue);
  });

  test('illegal and out-of-turn peer messages are ignored', () async {
    final (host, guest) = await _linkedSessions();
    await host.playLocal(4);
    await Future<void>.delayed(Duration.zero);
    // host sends another move right away (out of turn for X): peer ignores
    await host.transport.send('guest', 'xo:move:0');
    await Future<void>.delayed(Duration.zero);
    expect(guest.game.board[0], '');
    // garbage never crashes
    await host.transport.send('guest', 'xo:move:xyz');
    await host.transport.send('guest', 'hello');
    await Future<void>.delayed(Duration.zero);
    expect(guest.game.board[4], 'X');
  });

  test('a full game ends with the winner on both sides', () async {
    final (host, guest) = await _linkedSessions();
    await host.playLocal(0); // X
    await Future<void>.delayed(Duration.zero);
    await guest.playLocal(3); // O
    await Future<void>.delayed(Duration.zero);
    await host.playLocal(1); // X
    await Future<void>.delayed(Duration.zero);
    await guest.playLocal(4); // O
    await Future<void>.delayed(Duration.zero);
    await host.playLocal(2); // X wins top row
    await Future<void>.delayed(Duration.zero);
    expect(host.game.winner, XoWinner.x);
    expect(guest.game.winner, XoWinner.x);
    expect(host.statusText, 'ربحت!');
    expect(guest.statusText, 'خسرت');
    // board is locked after the win
    expect(await guest.playLocal(8), isFalse);
  });

  test('restart resets both boards', () async {
    final (host, guest) = await _linkedSessions();
    await host.playLocal(4);
    await Future<void>.delayed(Duration.zero);
    await guest.restart();
    await Future<void>.delayed(Duration.zero);
    expect(host.game.board.every((c) => c == ''), isTrue);
    expect(guest.game.board.every((c) => c == ''), isTrue);
    expect(host.myTurn, isTrue); // X starts again
  });

  test('quit marks the peer as gone', () async {
    final (host, guest) = await _linkedSessions();
    await guest.leave();
    await Future<void>.delayed(Duration.zero);
    expect(host.peerQuit, isTrue);
    expect(host.statusText, 'الخصم غادر');
    expect(await host.playLocal(0), isFalse);
  });
}
