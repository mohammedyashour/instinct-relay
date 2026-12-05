import 'dart:math';

/// Pure tic-tac-toe logic. No UI, no model calls: fully testable.
/// Board is 9 cells: '' empty, 'X' or 'O'. The user is always X and starts.
enum XoWinner { none, x, o, draw }

class XoGame {
  XoGame([List<String>? board])
    : board = board == null ? List.filled(9, '') : List.of(board);

  final List<String> board;

  static const lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  List<int> get empties => [
    for (var i = 0; i < 9; i++)
      if (board[i] == '') i,
  ];

  bool get full => empties.isEmpty;

  XoWinner get winner {
    for (final l in lines) {
      final a = board[l[0]];
      if (a != '' && a == board[l[1]] && a == board[l[2]]) {
        return a == 'X' ? XoWinner.x : XoWinner.o;
      }
    }
    return full ? XoWinner.draw : XoWinner.none;
  }

  /// The three winning cells for the current winner, or null.
  List<int>? get winningLine {
    for (final l in lines) {
      final a = board[l[0]];
      if (a != '' && a == board[l[1]] && a == board[l[2]]) return l;
    }
    return null;
  }

  bool play(int i, String mark) {
    if (i < 0 || i > 8 || board[i] != '' || winner != XoWinner.none) {
      return false;
    }
    board[i] = mark;
    return true;
  }
}

/// A random legal move (easy fallback).
int xoRandomMove(XoGame g, {Random? rng}) {
  final e = g.empties;
  return e[(rng ?? Random()).nextInt(e.length)];
}

/// Heuristic: win if possible, block if needed, then center, corner, side.
int xoHeuristicMove(XoGame g, String mark) {
  final other = mark == 'X' ? 'O' : 'X';
  for (final m in g.empties) {
    final t = XoGame(g.board)..play(m, mark);
    if (t.winner != XoWinner.none) return m;
  }
  for (final m in g.empties) {
    final t = XoGame(g.board)..play(m, other);
    if (t.winner != XoWinner.none) return m;
  }
  if (g.board[4] == '') return 4;
  for (final c in const [0, 2, 6, 8]) {
    if (g.board[c] == '') return c;
  }
  return g.empties.first;
}

/// Minimax: the optimal move for [mark]. Unbeatable; honest "hard" mode.
int xoBestMove(XoGame g, String mark) {
  final other = mark == 'X' ? 'O' : 'X';

  int score(XoGame b, String turn, int depth) {
    switch (b.winner) {
      case XoWinner.x:
        return mark == 'X' ? 10 - depth : depth - 10;
      case XoWinner.o:
        return mark == 'O' ? 10 - depth : depth - 10;
      case XoWinner.draw:
        return 0;
      case XoWinner.none:
        break;
    }
    var best = turn == mark ? -100 : 100;
    for (final m in b.empties) {
      final t = XoGame(b.board)..play(m, turn);
      final s = score(t, turn == 'X' ? 'O' : 'X', depth + 1);
      best = turn == mark ? max(best, s) : min(best, s);
    }
    return best;
  }

  var bestScore = -100;
  var best = g.empties.first;
  for (final m in g.empties) {
    final t = XoGame(g.board)..play(m, mark);
    final s = score(t, other, 1);
    if (s > bestScore) {
      bestScore = s;
      best = m;
    }
  }
  return best;
}

/// Renders the board for the model prompt, with the free cells numbered
/// 1-9 so the model only has to name one.
String xoBoardForPrompt(XoGame g) {
  final rows = <String>[];
  for (var r = 0; r < 3; r++) {
    final cells = <String>[];
    for (var c = 0; c < 3; c++) {
      final i = r * 3 + c;
      cells.add(g.board[i] == '' ? '${i + 1}' : g.board[i]);
    }
    rows.add(cells.join(' | '));
  }
  return rows.join('\n');
}
