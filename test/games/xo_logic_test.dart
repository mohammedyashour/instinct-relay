import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/xo_logic.dart';

void main() {
  test('win detection and winning line', () {
    final g = XoGame();
    expect(g.play(0, 'X'), isTrue);
    expect(g.play(1, 'X'), isTrue);
    expect(g.play(2, 'X'), isTrue);
    expect(g.winner, XoWinner.x);
    expect(g.winningLine, [0, 1, 2]);
    // no moves after the game is over
    expect(g.play(3, 'O'), isFalse);
  });

  test('draw and illegal moves', () {
    final g = XoGame(['X', 'O', 'X', 'X', 'O', 'O', 'O', 'X', '']);
    expect(g.play(8, 'X'), isTrue);
    expect(g.winner, XoWinner.draw);
    final g2 = XoGame();
    expect(g2.play(0, 'X'), isTrue);
    expect(g2.play(0, 'O'), isFalse);
    expect(g2.play(9, 'O'), isFalse);
  });

  test('heuristic wins and blocks', () {
    // O can win at 8
    final g = XoGame(['O', 'O', '', 'X', 'X', '', '', '', '']);
    expect(xoHeuristicMove(g, 'O'), 2);
    // O must block X at 5
    final g2 = XoGame(['X', 'X', '', '', '', '', '', '', '']);
    expect(xoHeuristicMove(g2, 'O'), 2);
    // empty board takes the center
    expect(xoHeuristicMove(XoGame(), 'O'), 4);
  });

  test('minimax vs minimax is always a draw', () {
    final g = XoGame();
    var turn = 'X';
    while (g.winner == XoWinner.none) {
      g.play(xoBestMove(g, turn), turn);
      turn = turn == 'X' ? 'O' : 'X';
    }
    expect(g.winner, XoWinner.draw);
  });

  test('minimax never loses to random play', () {
    final rng = Random(42);
    for (var game = 0; game < 30; game++) {
      final g = XoGame();
      var turn = 'X';
      while (g.winner == XoWinner.none) {
        final m = turn == 'O' ? xoBestMove(g, 'O') : xoRandomMove(g, rng: rng);
        g.play(m, turn);
        turn = turn == 'X' ? 'O' : 'X';
      }
      expect(g.winner, isNot(XoWinner.x), reason: 'game $game');
    }
  });

  test('prompt board numbers the free cells', () {
    final g = XoGame()
      ..play(0, 'X')
      ..play(4, 'O');
    final s = xoBoardForPrompt(g);
    expect(s.split('\n').length, 3);
    expect(s, contains('X'));
    expect(s, contains('O'));
    expect(s, contains('2'));
    expect(s, isNot(contains('1 |'))); // cell 1 taken by X
  });
}
