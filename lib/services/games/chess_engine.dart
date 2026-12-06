import 'dart:math';

import 'package:chess/chess.dart' as ch;

/// Local chess engine: the chess package (MIT, David Kopec 2014) owns rules
/// and legal move generation; this file is our hand-written alpha-beta with
/// a piece-square evaluation. No model involved. The MIT notice ships in the
/// app (see ChessPage about card) and below:
///
/// chess 0.8.1 (chess.dart) - Copyright (c) 2014 David Kopec - MIT License
const kChessLicenseNotice =
    'chess 0.8.1 (chess.dart)\nCopyright (c) 2014 David Kopec\n'
    'MIT License - https://pub.dev/packages/chess/license';

int _pieceVal(ch.PieceType t) {
  if (t == ch.Chess.PAWN) return 100;
  if (t == ch.Chess.KNIGHT) return 320;
  if (t == ch.Chess.BISHOP) return 330;
  if (t == ch.Chess.ROOK) return 500;
  if (t == ch.Chess.QUEEN) return 900;
  return 0; // king
}

/// Center bonus: knights and pawns like the middle of the board.
int _posBonus(ch.PieceType t, String sq) {
  final f = sq.codeUnitAt(0) - 97; // a=0..h=7
  final r = int.parse(sq[1]) - 1; // 1=0..8=7
  final dc = (3.5 - f).abs() + (3.5 - r).abs();
  final central = (7 - dc * 2).round();
  if (t == ch.Chess.KNIGHT) return central * 4;
  if (t == ch.Chess.PAWN) return central * 2;
  return central;
}

/// Positive favours white.
int chessEval(ch.Chess g) {
  var s = 0;
  for (var r = 8; r >= 1; r--) {
    for (var f = 0; f < 8; f++) {
      final sq = '${String.fromCharCode(97 + f)}$r';
      final p = g.get(sq);
      if (p == null) continue;
      final v = _pieceVal(p.type) + _posBonus(p.type, sq);
      s += p.color == ch.Chess.WHITE ? v : -v;
    }
  }
  return s;
}

/// Best move (SAN) for the side to move at [depth] plies, or null if none.
String? chessBestMove(ch.Chess g, int depth, {Random? rng}) {
  final moves = g.moves();
  if (moves.isEmpty) return null;
  final r = rng ?? Random();
  final me = g.turn;

  int ab(ch.Chess node, int d, int alpha, int beta) {
    if (node.in_checkmate) return node.turn == me ? -100000 - d : 100000 + d;
    if (node.in_stalemate || node.in_draw) return 0;
    if (d == 0) {
      final e = chessEval(node);
      return me == ch.Chess.WHITE ? e : -e;
    }
    final maximizing = node.turn == me;
    var best = maximizing ? -1000000 : 1000000;
    for (final m in node.moves()) {
      node.move(m);
      final s = ab(node, d - 1, alpha, beta);
      node.undo_move();
      if (maximizing) {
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

  var bestScore = -1000000;
  var bests = <String>[];
  for (final m in moves) {
    g.move(m);
    final s = ab(g, depth - 1, -1000000, 1000000);
    g.undo_move();
    if (s > bestScore) {
      bestScore = s;
      bests = [m as String];
    } else if (s == bestScore) {
      bests.add(m as String);
    }
  }
  return bests[r.nextInt(bests.length)];
}
