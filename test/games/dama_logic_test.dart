import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/dama_logic.dart';

void main() {
  test('initial position: 16 pieces per side, white to move', () {
    final g = DamaGame();
    expect(g.count(1), 16);
    expect(g.count(-1), 16);
    expect(g.turn, 1);
    expect(g.winner, 0);
  });

  test('men move forward or sideways, not backward or diagonally', () {
    final b = List.filled(64, 0);
    b[44] = 1; // white man at row 5 col 4
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1);
    final targets = moves.map((m) => m.to).toSet();
    expect(targets, {36, 45, 43}); // up, right, left
    expect(targets.contains(52), isFalse); // backward
    expect(targets.contains(35), isFalse); // diagonal
  });

  test('capture is mandatory over a quiet move', () {
    final b = List.filled(64, 0);
    b[36] = 1; // white man row 4 col 4
    b[35] = -1; // black man adjacent left
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1);
    expect(moves.every((m) => m.isCapture), isTrue);
    expect(moves.single.to, 34);
  });

  test('longest capture sequence must be chosen', () {
    final b = List.filled(64, 0);
    b[36] = 1;
    b[35] = -1;
    b[28] = -1; // second capture available after the first jump
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1);
    final maxLen = moves
        .map((m) => m.captured.length)
        .reduce((a, b) => a > b ? a : b);
    expect(moves.every((m) => m.captured.length == maxLen), isTrue);
  });

  test('apply crowns a man on the far row and flips the turn', () {
    final b = List.filled(64, 0);
    b[8] = 1; // white man one step from crowning
    final g = DamaGame.of(b);
    final m = g.legalMoves(1).firstWhere((m) => m.to == 0);
    expect(g.apply(m), isTrue);
    expect(g.board[0], 2); // crowned king
    expect(g.turn, -1);
  });

  test('king flies multiple squares', () {
    final b = List.filled(64, 0);
    b[60] = 2; // white king row 7 col 4
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1);
    final targets = moves.map((m) => m.to).toSet();
    expect(targets.contains(4), isTrue); // far end of the column
    expect(targets.contains(63), isTrue); // far end of the row
  });

  test('winner: side with no pieces loses', () {
    final b = List.filled(64, 0);
    b[0] = 1;
    final g = DamaGame.of(b);
    expect(g.winner, 1);
  });

  test('winner: side with no legal move loses', () {
    final b = List.filled(64, 0);
    b[0] = -1; // black man stuck in white's home corner
    b[1] = 1;
    b[8] = 1;
    b[2] = 1; // blocks the side capture landing
    b[16] = 1; // blocks the forward capture landing
    final g2 = DamaGame.of(b);
    expect(g2.legalMoves(-1), isEmpty);
    expect(g2.winner, 1);
  });

  test('engine returns a legal move at every depth', () {
    final g = DamaGame();
    for (final d in [1, 3, 5]) {
      final m = damaBestMove(g, -1, d, rng: Random(1));
      expect(m, isNotNull);
      final legal = g.legalMoves(-1);
      expect(legal.any((l) => l.from == m!.from && l.to == m.to), isTrue);
    }
  });

  test('engine takes a free capture', () {
    final b = List.filled(64, 0);
    b[12] = -1; // black man
    b[20] = 1; // white man below, capturable
    final g = DamaGame.of(b);
    final m = damaBestMove(g, -1, 3, rng: Random(1))!;
    expect(m.isCapture, isTrue);
  });

  test('mandatory capture elsewhere leaves a king with no legal moves', () {
    final b = List<int>.filled(64, 0);
    b[2] = 2; // white king, row 0
    b[4 * 8] = -1; // black man
    b[5 * 8] = 1; // white man that must capture it
    b[7 * 8 + 7] = -1;
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1);
    expect(moves.every((m) => m.isCapture), isTrue);
    expect(moves.where((m) => m.from == 2), isEmpty);
    expect(moves.where((m) => m.from == 5 * 8), isNotEmpty);
  });

  test('without a capture a king flies along open lines', () {
    final b = List<int>.filled(64, 0);
    b[2] = 2;
    b[7 * 8 + 7] = -1;
    final g = DamaGame.of(b);
    final moves = g.legalMoves(1).where((m) => m.from == 2).toList();
    expect(moves, isNotEmpty);
    expect(moves.any((m) => m.to == 7 * 8 + 2), isTrue);
    expect(moves.any((m) => m.to == 7), isTrue);
  });
}
