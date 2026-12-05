import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/bingo_logic.dart';

void main() {
  test('shuffled cards hold 1-25 exactly once', () {
    final c = BingoCard.shuffled(Random(1));
    expect(c.cells.length, kBingoMax);
    expect(Set.of(c.cells), List.generate(kBingoMax, (i) => i + 1).toSet());
  });

  test('strike, lines and bingo', () {
    final c = BingoCard(List.generate(kBingoMax, (i) => i + 1));
    expect(c.strike(1), isTrue);
    expect(c.strike(1), isFalse); // already struck
    expect(c.strike(99), isFalse);
    // first row is 1-5
    for (final n in [2, 3, 4, 5]) {
      c.strike(n);
    }
    expect(c.lineCount, 1);
    expect(c.bingo, isFalse);
    // complete 4 more lines: columns 0 and 1 (need 6,11,16,21 and 7,12,17,22)
    for (final n in [6, 11, 16, 21, 7, 12, 17, 22]) {
      c.strike(n);
    }
    expect(c.lineCount, 3);
    // both diagonals: main (1,7,13,19,25) and anti (5,9,13,17,21)
    for (final n in [13, 19, 25, 9]) {
      c.strike(n);
    }
    expect(c.lineCount, greaterThanOrEqualTo(5));
    expect(c.bingo, isTrue);
  });

  test('call strikes every card, advances the turn, sets the winner', () {
    final g = BingoGame.start(2, ['A', 'B'], rng: Random(3));
    expect(g.current.isUser, isTrue);
    expect(g.call(1), isTrue);
    expect(g.called, [1]);
    expect(g.current.name, 'A');
    for (final p in g.players) {
      expect(p.card.isStruckNumber(1), isTrue);
    }
    expect(g.call(1), isFalse); // already called
    // near-win on the user's card: rows 0-3 plus four cells of row 4
    // (detection happens in call(), so the winner is not set yet)
    final u = g.players[0].card;
    for (var i = 0; i < 24; i++) {
      final n = u.cells[i];
      if (!g.called.contains(n)) g.called.add(n);
      for (final p in g.players) {
        p.card.strike(n);
      }
    }
    expect(u.bingo, isTrue);
    expect(g.winner, isNull);
    final lastIdx = [
      20, 21, 22, 23, 24,
    ].firstWhere((i) => !g.called.contains(u.cells[i]));
    g.turn = 0;
    expect(g.call(u.cells[lastIdx]), isTrue);
    expect(g.winner?.isUser, isTrue);
    // no calls after a winner (any number, called or not)
    expect(g.call(u.cells[0]), isFalse);
  });

  test('heuristicCall returns a remaining number', () {
    final g = BingoGame.start(1, ['A'], rng: Random(5));
    g.call(10);
    final n = g.heuristicCall(g.players[1]);
    expect(g.remaining, contains(n));
  });

  test('remaining shrinks with calls', () {
    final g = BingoGame.start(1, ['A'], rng: Random(7));
    expect(g.remaining.length, kBingoMax);
    g.call(5);
    expect(g.remaining.length, kBingoMax - 1);
    expect(g.remaining, isNot(contains(5)));
  });
}
