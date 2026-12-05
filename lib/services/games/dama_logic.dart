import 'dart:math';

/// ضاما (Turkish/Arab-style draughts) on 8x8, pure logic, no UI:
/// - men move one square forward or sideways (never diagonally, never back)
/// - captures jump orthogonally over an adjacent enemy onto an empty square
/// - captures are mandatory; a sequence capturing the most pieces must be
///   chosen (multi-jumps continue while captures exist)
/// - a man reaching the far row becomes a king and stops (no same-turn
///   continuation after crowning)
/// - kings fly any distance orthogonally and capture by landing anywhere
///   past the jumped piece
/// Pieces: 1 = man, 2 = king; positive = white (the user, moves up from
/// rows 5-6 toward row 0), negative = black (the engine, rows 1-2).
const kDamaSize = 8;

class DamaMove {
  const DamaMove(this.from, this.path, this.captured);
  final int from;

  /// Squares visited, from excluded. path.last is the landing square.
  final List<int> path;

  /// Captured squares, in order.
  final List<int> captured;

  int get to => path.last;
  bool get isCapture => captured.isNotEmpty;
}

class DamaGame {
  DamaGame() : board = List.filled(64, 0) {
    for (var i = 8; i < 24; i++) {
      board[i] = -1; // black rows 1-2
    }
    for (var i = 40; i < 56; i++) {
      board[i] = 1; // white rows 5-6
    }
  }
  DamaGame.of(this.board);

  final List<int> board;
  int turn = 1; // 1 = white (user), -1 = black (engine)

  static int row(int i) => i ~/ 8;
  static int col(int i) => i % 8;
  static bool inside(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

  /// All legal moves for [side]. When any capture exists, only the longest
  /// capture sequences are legal (mandatory maximum capture).
  List<DamaMove> legalMoves(int side) {
    final captures = <DamaMove>[];
    final quiet = <DamaMove>[];
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p == 0 || (p > 0) != (side > 0)) continue;
      _capturesFrom(i, [i], [], board.toList(), captures);
      if (captures.isEmpty) quiet.addAll(_quietFrom(i));
    }
    if (captures.isEmpty) return quiet;
    var best = 0;
    for (final m in captures) {
      if (m.captured.length > best) best = m.captured.length;
    }
    return [
      for (final m in captures)
        if (m.captured.length == best) m,
    ];
  }

  List<DamaMove> _quietFrom(int i) {
    final p = board[i];
    final out = <DamaMove>[];
    final r = row(i), c = col(i);
    if (p.abs() == 2) {
      for (final d in const [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ]) {
        var rr = r + d[0], cc = c + d[1];
        while (inside(rr, cc) && board[rr * 8 + cc] == 0) {
          out.add(DamaMove(i, [rr * 8 + cc], const []));
          rr += d[0];
          cc += d[1];
        }
      }
    } else {
      final fwd = p > 0 ? -1 : 1;
      for (final d in [
        [fwd, 0],
        [0, -1],
        [0, 1],
      ]) {
        final rr = r + d[0], cc = c + d[1];
        if (inside(rr, cc) && board[rr * 8 + cc] == 0) {
          out.add(DamaMove(i, [rr * 8 + cc], const []));
        }
      }
    }
    return out;
  }

  /// DFS all capture sequences starting at [i]. [b] is the working board
  /// with earlier jumps applied; [visited] holds the piece's path so far.
  void _capturesFrom(
    int i,
    List<int> path,
    List<int> captured,
    List<int> b,
    List<DamaMove> out,
  ) {
    final p = b[i];
    if (p == 0) return;
    final side = p > 0 ? 1 : -1;
    final r = row(i), c = col(i);
    var found = false;
    if (p.abs() == 2) {
      // flying king: slide, jump, land anywhere beyond
      for (final d in const [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ]) {
        var rr = r + d[0], cc = c + d[1];
        while (inside(rr, cc) && b[rr * 8 + cc] == 0) {
          rr += d[0];
          cc += d[1];
        }
        if (!inside(rr, cc)) continue;
        final mid = rr * 8 + cc;
        if ((b[mid] > 0) == (side > 0) || b[mid] == 0) continue;
        if (captured.contains(mid)) continue;
        var lr = rr + d[0], lc = cc + d[1];
        while (inside(lr, lc) && b[lr * 8 + lc] == 0) {
          found = true;
          final land = lr * 8 + lc;
          final nb = b.toList();
          nb[i] = 0;
          nb[land] = p;
          nb[mid] = 0;
          _capturesFrom(land, [...path, land], [...captured, mid], nb, out);
          lr += d[0];
          lc += d[1];
        }
      }
    } else {
      for (final d in const [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ]) {
        final mr = r + d[0], mc = c + d[1];
        final lr = r + 2 * d[0], lc = c + 2 * d[1];
        if (!inside(lr, lc)) continue;
        final mid = mr * 8 + mc, land = lr * 8 + lc;
        if (b[mid] == 0 || (b[mid] > 0) == (side > 0)) continue;
        if (b[land] != 0) continue;
        // a man that lands on the far row is crowned and stops
        final crowned = (side > 0 && lr == 0) || (side < 0 && lr == 7);
        found = true;
        final nb = b.toList();
        nb[i] = 0;
        nb[land] = crowned ? 2 * side : p;
        nb[mid] = 0;
        if (crowned) {
          out.add(
            DamaMove(
              path.first,
              [...path.sublist(1), land],
              [...captured, mid],
            ),
          );
        } else {
          _capturesFrom(land, [...path, land], [...captured, mid], nb, out);
        }
      }
    }
    if (!found && captured.isNotEmpty) {
      out.add(DamaMove(path.first, path.sublist(1), captured));
    }
  }

  /// Apply a legal move. Returns false for an illegal move.
  bool apply(DamaMove m) {
    if (!legalMoves(turn).any(
      (l) =>
          l.from == m.from &&
          l.to == m.to &&
          l.captured.length == m.captured.length,
    )) {
      return false;
    }
    final p = board[m.from];
    board[m.from] = 0;
    for (final c in m.captured) {
      board[c] = 0;
    }
    final crowned =
        p.abs() == 1 &&
        ((p > 0 && row(m.to) == 0) || (p < 0 && row(m.to) == 7));
    board[m.to] = crowned ? 2 * (p > 0 ? 1 : -1) : p;
    turn = -turn;
    return true;
  }

  int count(int side) =>
      board.where((p) => p != 0 && (p > 0) == (side > 0)).length;

  /// side > 0 won, side < 0 won, 0 = game on.
  int get winner {
    for (final s in const [1, -1]) {
      if (count(s) == 0) return -s;
      if (legalMoves(s).isEmpty) return -s;
    }
    return 0;
  }
}

/// Simple evaluation + alpha-beta. Positive favours white.
int _eval(DamaGame g) {
  var s = 0;
  for (var i = 0; i < 64; i++) {
    final p = g.board[i];
    if (p == 0) continue;
    var v = p.abs() == 2 ? 50 : 10;
    if (p.abs() == 1) {
      // advancement bonus
      v += p > 0 ? (7 - DamaGame.row(i)) : DamaGame.row(i);
    }
    s += p > 0 ? v : -v;
  }
  return s;
}

/// Engine move for [side] at [depth]. Honest difficulty: 1/3/5 plies.
DamaMove? damaBestMove(DamaGame g, int side, int depth, {Random? rng}) {
  final moves = g.legalMoves(side);
  if (moves.isEmpty) return null;
  final r = rng ?? Random();

  int ab(DamaGame node, int d, int alpha, int beta, int turn) {
    final w = node.winner;
    if (w != 0) return w == side ? 10000 + d : -10000 - d;
    if (d == 0) return _eval(node) * side;
    final ms = node.legalMoves(turn);
    var best = turn == side ? -100000 : 100000;
    for (final m in ms) {
      final nb = DamaGame.of(node.board.toList())..turn = turn;
      nb.apply(m);
      final s = ab(nb, d - 1, alpha, beta, -turn);
      if (turn == side) {
        if (s > best) best = s;
        if (best > alpha) alpha = best;
      } else {
        if (s < best) best = s;
        if (best < beta) beta = best;
      }
      if (beta <= alpha) break;
    }
    return best;
  }

  var bestScore = -100000;
  var bests = <DamaMove>[];
  for (final m in moves) {
    final nb = DamaGame.of(g.board.toList())..turn = side;
    nb.apply(m);
    final s = ab(nb, depth - 1, -100000, 100000, -side);
    if (s > bestScore) {
      bestScore = s;
      bests = [m];
    } else if (s == bestScore) {
      bests.add(m);
    }
  }
  return bests[r.nextInt(bests.length)];
}
