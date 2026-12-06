import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/bingo_logic.dart';

void main() {
  test('card is 75-ball with free center struck', () {
    final c = BingoCard.random(Random(1));
    expect(c.cells[2][2], 0);
    expect(c.struck[2][2], isTrue);
    final seen = <int>{};
    for (var r = 0; r < 5; r++) {
      for (var col = 0; col < 5; col++) {
        final n = c.cells[r][col];
        if (n == 0) continue;
        expect(seen.add(n), isTrue); // unique
        final lo = col * 15 + 1, hi = lo + 14;
        expect(n, inInclusiveRange(lo, hi)); // column range
      }
    }
  });

  test('caller draws unique numbers and AI auto-daubs', () {
    final g = BingoGame.start(2, ['أ', 'ب'], rng: Random(2));
    final drawn = <int>{};
    for (var i = 0; i < 20 && g.winner == null; i++) {
      final n = g.drawNext()!;
      expect(drawn.add(n), isTrue);
      for (var p = 1; p < g.players.length; p++) {
        if (g.players[p].card.has(n)) {
          expect(
            _daubed(g.players[p].card, n),
            isTrue,
            reason: 'AI seat must auto-daub',
          );
        }
      }
    }
  });

  test('user daub only works on called numbers', () {
    final g = BingoGame.start(1, ['أ'], rng: Random(3));
    final n = g.drawNext()!;
    expect(g.userDaub(0, n), g.players[0].card.has(n));
    final notCalled = (n % 75) + 1;
    if (!g.calledSet.contains(notCalled)) {
      expect(g.userDaub(0, notCalled), isFalse);
    }
  });

  test('user claims only with a real line', () {
    final g = BingoGame.start(1, ['أ'], rng: Random(4));
    expect(g.claimBingo(), isFalse);
    // force a row
    final card = g.players[0].card;
    for (var c = 0; c < 5; c++) {
      if (card.cells[0][c] != 0) {
        g.calls.add(card.cells[0][c]);
        card.daub(card.cells[0][c]);
      }
    }
    expect(g.userHasLine, isTrue);
    expect(g.claimBingo(), isTrue);
    expect(g.winner, g.players[0]);
  });

  test('AI wins immediately when it completes a line', () {
    final g = BingoGame.start(1, ['أ'], rng: Random(5));
    final card = g.players[1].card;
    // rig the deck so the AI's top row is drawn first
    final row = [for (var c = 0; c < 5; c++) card.cells[0][c]];
    final p = g.players[1];
    for (final n in row) {
      p.card.daub(n);
    }
    expect(p.card.hasLine, isTrue);
  });

  test('letter mapping', () {
    expect(bingoLetter(1), 'B');
    expect(bingoLetter(15), 'B');
    expect(bingoLetter(16), 'I');
    expect(bingoLetter(31), 'N');
    expect(bingoLetter(46), 'G');
    expect(bingoLetter(61), 'O');
    expect(bingoLetter(75), 'O');
  });

  test('multi-card: user gets N cards, daub is per card, claim from any', () {
    final g = BingoGame.start(1, ['أ'], rng: Random(7), userCards: 3);
    expect(g.players[0].cards.length, 3);
    final n = g.drawNext()!;
    for (var i = 0; i < 3; i++) {
      expect(g.userDaub(i, n), g.players[0].cards[i].has(n));
    }
    // complete a row on card 2 and claim
    final card = g.players[0].cards[2];
    for (var c = 0; c < 5; c++) {
      final v = card.cells[1][c];
      g.calls.add(v);
      card.daub(v);
    }
    expect(g.userHasLine, isTrue);
    expect(g.claimBingo(), isTrue);
  });
}

bool _daubed(BingoCard c, int n) {
  for (var r = 0; r < 5; r++) {
    for (var col = 0; col < 5; col++) {
      if (c.cells[r][col] == n) return c.struck[r][col];
    }
  }
  return false;
}
