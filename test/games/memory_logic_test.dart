import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/memory_logic.dart';

void main() {
  test('board has 8 pairs shuffled', () {
    final g = MemoryGame();
    expect(g.cards.length, 16);
    final counts = <String, int>{};
    for (final c in g.cards) {
      counts[c] = (counts[c] ?? 0) + 1;
    }
    expect(counts.length, 8);
    expect(counts.values.every((v) => v == 2), isTrue);
  });

  test('flip flow: first, match reveals, miss keeps hidden, moves count', () {
    final g = MemoryGame.of([
      'a', 'b', 'a', 'b',
      'c', 'd', 'c', 'd',
      'e', 'f', 'e', 'f',
      'g', 'h', 'g', 'h',
    ]);
    expect(g.flip(0), 'first');
    expect(g.flip(0), 'ignore'); // same card
    expect(g.flip(2), 'match');
    expect(g.revealed[0], isTrue);
    expect(g.revealed[2], isTrue);
    expect(g.moves, 1);
    expect(g.flip(1), 'first');
    expect(g.flip(4), 'miss');
    expect(g.revealed[1], isFalse);
    expect(g.moves, 2);
    expect(g.won, isFalse);
  });

  test('winning awards once all pairs matched', () {
    final g = MemoryGame.of([
      'a', 'a', 'b', 'b',
      'c', 'c', 'd', 'd',
      'e', 'e', 'f', 'f',
      'g', 'g', 'h', 'h',
    ]);
    for (var i = 0; i < 16; i += 2) {
      g.flip(i);
      expect(g.flip(i + 1), 'match');
    }
    expect(g.won, isTrue);
    expect(g.moves, 8);
    expect(g.flip(0), 'ignore'); // game over
  });
}
