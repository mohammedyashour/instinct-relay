import 'dart:math';

/// Memory / matching pairs (4x4, 8 pairs). Pure logic, solo, local.
const kMemoryPairs = 8;
const kMemoryCells = 16;
const kMemoryWinPoints = 20;

class MemoryGame {
  MemoryGame({Random? rng}) {
    final r = rng ?? Random();
    final emojis = ['🦊', '🌙', '⭐', '🍉', '🐪', '🌴', '⚽', '🎈'];
    cards = [...emojis, ...emojis]..shuffle(r);
    revealed = List.filled(kMemoryCells, false);
  }

  /// Visible test constructor.
  MemoryGame.of(this.cards) : revealed = List.filled(kMemoryCells, false);

  late final List<String> cards;
  late final List<bool> revealed;

  int? _first;
  int moves = 0;

  bool get won => revealed.every((v) => v);

  /// Flip cell [i]. Returns ('match'|'miss'|'first'|'ignore').
  String flip(int i) {
    if (won || revealed[i] || i == _first) return 'ignore';
    if (_first == null) {
      _first = i;
      return 'first';
    }
    final j = _first!;
    _first = null;
    moves++;
    if (cards[j] == cards[i]) {
      revealed[j] = true;
      revealed[i] = true;
      return 'match';
    }
    return 'miss';
  }

  /// Cards to show face-up right now: matched plus the two being compared.
  /// [peek] is the second card of a pending miss (shown briefly by the UI).
  bool faceUp(int i, int? peek) =>
      revealed[i] || i == _first || (peek != null && i == peek);
}
