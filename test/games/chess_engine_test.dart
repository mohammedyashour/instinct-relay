import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/chess_engine.dart';

void main() {
  test('starting position eval is zero and 20 legal moves exist', () {
    final g = ch.Chess();
    expect(chessEval(g), 0);
    expect(g.moves().length, 20);
  });

  test('engine returns a legal move at every depth', () {
    final g = ch.Chess();
    for (final d in [1, 3]) {
      final m = chessBestMove(g, d, rng: Random(1));
      expect(m, isNotNull);
      expect(g.moves(), contains(m));
    }
  });

  test('engine takes a hanging queen', () {
    // white queen en prise on d5, black to move wins it with Qxd5? build FEN:
    // black queen on d8 can take a white queen on d5 if path clear
    final g = ch.Chess.fromFEN(
      'rnbqkbnr/ppp1pppp/8/3Q4/8/8/PPPPPPPP/RNB1KBNR b KQkq - 0 1',
    );
    final m = chessBestMove(g, 3, rng: Random(1))!;
    // any capture of the queen is the clearly best move
    final before = chessEval(g);
    g.move(m);
    final after = chessEval(g);
    expect(after < before, isTrue); // eval swung toward black
  });

  test('engine finds mate in one', () {
    // back-rank mate: white to move, Ra8#
    final g = ch.Chess.fromFEN('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1');
    final m = chessBestMove(g, 3, rng: Random(1))!;
    g.move(m);
    expect(g.in_checkmate, isTrue);
  });

  test('eval rewards material', () {
    final g = ch.Chess.fromFEN(
      'rnb1kbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    );
    expect(chessEval(g) > 800, isTrue); // white up a queen
  });
}
