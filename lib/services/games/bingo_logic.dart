import 'dart:math';

/// Caller-based Bingo (Bingo Blitz style), pure logic, no UI, no model:
/// 75-ball cards (B 1-15, I 16-30, N 31-45 free center, G 46-60, O 61-75).
/// The caller draws numbers one at a time; the user daubs by tapping, AI
/// seats auto-daub. First player to complete a line (row, column or
/// diagonal) wins.
const kBingoSize = 5;
const kBingoMax = 75;

String bingoLetter(int n) => n <= 15
    ? 'B'
    : n <= 30
    ? 'I'
    : n <= 45
    ? 'N'
    : n <= 60
    ? 'G'
    : 'O';

class BingoCard {
  BingoCard._(this.cells, this.struck);

  /// cells[r][c], row-major. Center (2,2) is the free space (0, pre-struck).
  final List<List<int>> cells;
  final List<List<bool>> struck;

  factory BingoCard.random(Random rng) {
    List<int> col(int lo) =>
        (List.generate(15, (i) => lo + i)..shuffle(rng)).take(5).toList();
    final b = col(1), i = col(16), n = col(31), g = col(46), o = col(61);
    final cells = List.generate(5, (r) => [b[r], i[r], n[r], g[r], o[r]]);
    cells[2][2] = 0; // free
    final struck = List.generate(5, (_) => List.filled(5, false));
    struck[2][2] = true;
    return BingoCard._(cells, struck);
  }

  bool has(int n) {
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        if (cells[r][c] == n) return true;
      }
    }
    return false;
  }

  /// Daub [n] if present and not already daubed. True when newly daubed.
  bool daub(int n) {
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        if (cells[r][c] == n && !struck[r][c]) {
          struck[r][c] = true;
          return true;
        }
      }
    }
    return false;
  }

  bool get hasLine {
    for (var r = 0; r < 5; r++) {
      if (struck[r].every((v) => v)) return true;
    }
    for (var c = 0; c < 5; c++) {
      var ok = true;
      for (var r = 0; r < 5; r++) {
        ok = ok && struck[r][c];
      }
      if (ok) return true;
    }
    var d1 = true, d2 = true;
    for (var k = 0; k < 5; k++) {
      d1 = d1 && struck[k][k];
      d2 = d2 && struck[k][4 - k];
    }
    return d1 || d2;
  }

  /// Numbers on this card already called but not yet daubed (missed daubs).
  bool missedAny(Set<int> called) {
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        if (!struck[r][c] && called.contains(cells[r][c])) return true;
      }
    }
    return false;
  }
}

class BingoPlayer {
  BingoPlayer(this.name, this.cards, {this.isUser = false});

  /// Single-card convenience constructor.
  BingoPlayer.one(this.name, BingoCard card, {this.isUser = false})
    : cards = [card];

  final String name;

  /// 1-4 cards for the user (multi-card play), 1 for AI seats.
  final List<BingoCard> cards;
  final bool isUser;

  /// First card (AI seats always have exactly one).
  BingoCard get card => cards.first;

  bool get hasLine => cards.any((c) => c.hasLine);
}

class BingoGame {
  BingoGame._(this.players, this._deck, this._rng);

  final List<BingoPlayer> players;
  final List<int> _deck;
  final Random _rng;

  /// Numbers drawn so far, in order (last = current call).
  final List<int> calls = [];

  /// Index into players of the winner, or null.
  BingoPlayer? winner;

  Set<int> get calledSet => calls.toSet();
  int? get currentCall => calls.isEmpty ? null : calls.last;
  int get remaining => _deck.length;

  factory BingoGame.start(
    int aiCount,
    List<String> aiNames, {
    Random? rng,
    int userCards = 1,
  }) {
    final r = rng ?? Random();
    final players = <BingoPlayer>[
      BingoPlayer(
        'أنت',
        [for (var i = 0; i < userCards; i++) BingoCard.random(r)],
        isUser: true,
      ),
      for (var i = 0; i < aiCount; i++)
        BingoPlayer.one(aiNames[i], BingoCard.random(r)),
    ];
    final deck = List.generate(kBingoMax, (i) => i + 1)..shuffle(r);
    return BingoGame._(players, deck, r);
  }

  /// Caller draws the next number. AI seats daub it automatically; the user
  /// must daub by tapping. Returns the drawn number, or null when the deck
  /// is empty. A seat that completes a line wins immediately (AI seats
  /// claim on their own; the user must press BINGO to claim).
  int? drawNext() {
    if (winner != null || _deck.isEmpty) return null;
    final n = _deck.removeLast();
    calls.add(n);
    for (final p in players) {
      if (p.isUser) continue;
      for (final c in p.cards) {
        c.daub(n);
      }
      if (p.hasLine) winner = p;
    }
    return n;
  }

  /// User daubs [n] on their card [cardIndex] (only legal when it was
  /// called and is on that card).
  bool userDaub(int cardIndex, int n) {
    if (winner != null || !calledSet.contains(n)) return false;
    final cards = players[0].cards;
    if (cardIndex < 0 || cardIndex >= cards.length) return false;
    return cards[cardIndex].daub(n);
  }

  /// User claims bingo. Valid only with a real completed line on any card.
  bool claimBingo() {
    if (winner != null) return false;
    if (!players[0].hasLine) return false;
    winner = players[0];
    return true;
  }

  bool get userHasLine => players[0].hasLine;
}
