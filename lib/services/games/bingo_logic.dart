import 'dart:math';

/// Pure Bingo logic (5x5 card, numbers 1-25). No UI, no model calls.
/// Players take turns calling a number; every card strikes it. Completed
/// lines (rows/columns/diagonals) spell B-I-N-G-O; 5 lines win.
const kBingoSize = 5;
const kBingoMax = 25;
const kBingoWinLines = 5;

class BingoCard {
  BingoCard(List<int> numbers)
    : assert(numbers.length == kBingoMax),
      cells = List.of(numbers),
      struck = List.filled(kBingoMax, false);

  /// Shuffled 1-25 card.
  factory BingoCard.shuffled(Random rng) =>
      BingoCard(List.generate(kBingoMax, (i) => i + 1)..shuffle(rng));

  /// numbers in row-major order.
  final List<int> cells;
  final List<bool> struck;

  int get size => kBingoSize;

  /// Strike [n] if present. True when it was newly struck.
  bool strike(int n) {
    final i = cells.indexOf(n);
    if (i < 0 || struck[i]) return false;
    struck[i] = true;
    return true;
  }

  bool isStruckNumber(int n) {
    final i = cells.indexOf(n);
    return i >= 0 && struck[i];
  }

  static const _lines = [
    [0, 1, 2, 3, 4],
    [5, 6, 7, 8, 9],
    [10, 11, 12, 13, 14],
    [15, 16, 17, 18, 19],
    [20, 21, 22, 23, 24],
    [0, 5, 10, 15, 20],
    [1, 6, 11, 16, 21],
    [2, 7, 12, 17, 22],
    [3, 8, 13, 18, 23],
    [4, 9, 14, 19, 24],
    [0, 6, 12, 18, 24],
    [4, 8, 12, 16, 20],
  ];

  int get lineCount =>
      _lines.where((l) => l.every((i) => struck[i])).length;

  bool get bingo => lineCount >= kBingoWinLines;

  /// The line indexes (into _lines) completed, newest last is not tracked.
  List<int> get completedLines => [
    for (var i = 0; i < _lines.length; i++)
      if (_lines[i].every((c) => struck[c])) i,
  ];
}

class BingoPlayer {
  BingoPlayer(this.name, this.card, {this.isUser = false, this.modelKey});
  final String name;
  final BingoCard card;
  final bool isUser;

  /// Installed model key playing this seat (null for the user).
  final String? modelKey;
  int get lines => card.lineCount;
}

class BingoGame {
  BingoGame(this.players, {Random? rng})
    : _rng = rng ?? Random();

  factory BingoGame.start(int aiCount, List<String> aiNames, {Random? rng}) {
    final r = rng ?? Random();
    return BingoGame([
      BingoPlayer('أنت', BingoCard.shuffled(r), isUser: true),
      for (final n in aiNames) BingoPlayer(n, BingoCard.shuffled(r)),
    ], rng: r);
  }

  final List<BingoPlayer> players;
  final Random _rng;
  final called = <int>[];
  int turn = 0;
  BingoPlayer? winner;

  List<int> get remaining => [
    for (var n = 1; n <= kBingoMax; n++)
      if (!called.contains(n)) n,
  ];

  BingoPlayer get current => players[turn % players.length];

  /// Call [n] for the current player: strikes every card, advances the
  /// turn, sets [winner] when someone reaches BINGO. False if illegal.
  bool call(int n) {
    if (winner != null || n < 1 || n > kBingoMax || called.contains(n)) {
      return false;
    }
    called.add(n);
    for (final p in players) {
      p.card.strike(n);
    }
    for (final p in players) {
      if (p.card.bingo) {
        winner = p;
        break;
      }
    }
    turn++;
    return true;
  }

  /// Heuristic call for a stuck AI: the remaining number that completes the
  /// most of its own nearly-done lines. Honest fallback, never a bad move.
  int heuristicCall(BingoPlayer p) {
    final left = remaining;
    if (left.isEmpty) return 1;
    var best = left.first;
    var bestScore = -1;
    for (final n in left) {
      final i = p.card.cells.indexOf(n);
      var s = 0;
      for (final l in BingoCard._lines) {
        if (!l.contains(i)) continue;
        final struck = l.where((c) => p.card.struck[c]).length;
        if (struck > s) s = struck;
      }
      if (s > bestScore) {
        bestScore = s;
        best = n;
      }
    }
    return best;
  }

  int randomCall() => remaining[_rng.nextInt(remaining.length)];

  /// Renders [p]'s card for the model prompt.
  String cardForPrompt(BingoPlayer p) {
    final rows = <String>[];
    for (var r = 0; r < kBingoSize; r++) {
      final cells = <String>[];
      for (var c = 0; c < kBingoSize; c++) {
        final i = r * kBingoSize + c;
        cells.add(
          p.card.struck[i] ? '[${p.card.cells[i]}]' : '${p.card.cells[i]}',
        );
      }
      rows.add(cells.join(' '));
    }
    return rows.join('\n');
  }
}
