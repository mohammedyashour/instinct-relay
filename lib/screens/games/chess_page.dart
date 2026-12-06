import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/chess_engine.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Engine move on a background isolate: the chess package's move generation
/// is heavy, so deep searches must never block the UI thread (a frozen page
/// looks exactly like dead taps). FEN in, SAN out.
String? _bestMoveFromFen(Map<String, Object> args) {
  final g = ch.Chess.fromFEN(args['fen']! as String, check_validity: false);
  return chessBestMove(g, args['depth']! as int);
}

enum ChessDifficulty { easy, medium, hard }

const _diffKeys = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _diffDepth = {'easy': 1, 'medium': 3, 'hard': 5};

/// Chess against a local hand-written engine (alpha-beta over the chess
/// package's legal moves). No model involved; the license of the rules
/// library is shown in-app below the board.
class ChessPage extends StatefulWidget {
  const ChessPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<ChessPage> createState() => _ChessPageState();
}

class _ChessPageState extends State<ChessPage> {
  ch.Chess _g = ch.Chess();
  ChessDifficulty _diff = ChessDifficulty.easy;
  bool _thinking = false;
  String _note = '';
  bool _awarded = false;
  String? _selected;
  List<Map<String, dynamic>> _movesForSelected = const [];
  String? _lastFrom;
  String? _lastTo;

  /// Temporary on-device diagnostic (remove after the dead-taps bug is
  /// solved): the last square tap that reached the callback, shown under
  /// the board. If taps never update this, the callbacks are not firing on
  /// that build at all.
  String? _lastTap;

  String get _diffKey => _diff.name;

  void _newRound() {
    setState(() {
      _g = ch.Chess();
      _thinking = false;
      _note = '';
      _awarded = false;
      _selected = null;
      _movesForSelected = const [];
      _lastFrom = null;
      _lastTo = null;
    });
  }

  /// Verbose legal moves as the package actually returns them: pretty-move
  /// Maps with san/from/to/captured/flags (NOT Move objects — the old cast
  /// to ch.Move threw on every tap on device).
  List<Map<String, dynamic>> _verboseMoves() => [
    for (final m in _g.moves({'verbose': true}))
      (m as Map).cast<String, dynamic>(),
  ];

  void _tap(String sq) {
    setState(() => _lastTap = sq); // diagnostic: fires before any guard
    if (_thinking || _g.game_over || _g.turn != ch.Chess.WHITE) return;
    try {
      if (_selected != null) {
        final cand = _movesForSelected.where((m) => m['to'] == sq);
        if (cand.isNotEmpty) {
          final m = cand.first;
          // promotion flag 'p': auto-queen
          _playUser(
            '${m['from']}',
            '${m['to']}',
            promote: '${m['flags']}'.contains('p'),
          );
          return;
        }
      }
      final p = _g.get(sq);
      if (p != null && p.color == ch.Chess.WHITE) {
        final all = _verboseMoves();
        setState(() {
          _selected = sq;
          _movesForSelected = [
            for (final m in all)
              if (m['from'] == sq) m,
          ];
        });
      } else {
        setState(() {
          _selected = null;
          _movesForSelected = const [];
        });
      }
    } catch (e) {
      // Never swallow a tap-path error silently: on release builds an
      // unthrown-here exception looks exactly like dead taps.
      setState(() => _note = 'صار خطأ باللمسة: $e');
    }
  }

  Future<void> _playUser(String from, String to, {bool promote = false}) async {
    try {
      final isCapture = _g.get(to) != null;
      setState(() {
        _g.move({
          'from': from,
          'to': to,
          if (promote) 'promotion': 'q',
        });
        _lastFrom = from;
        _lastTo = to;
        _selected = null;
        _movesForSelected = const [];
        _note = '';
      });
      Sfx.instance.play(isCapture ? 'chess_capture' : 'chess_move');
      await _finishIfOver();
      if (!_g.game_over) await _engineMove();
    } catch (e) {
      if (mounted) setState(() => _note = 'صار خطأ بالنقلة: $e');
    }
  }

  Future<void> _finishIfOver() async {
    if (!_g.game_over || _awarded) return;
    _awarded = true;
    if (_g.in_checkmate) {
      if (_g.turn == ch.Chess.BLACK) {
        final pts = kChessWinPoints[_diffKey] ?? 30;
        await widget.points.award(pts, 'chess:$_diffKey');
        setState(() => _note = 'كش مات، ربحت! +$pts نقطة');
        _showResult(GameOutcome.win, _diff.index + 1, pts);
      } else {
        setState(() => _note = 'كش مات عليك. خسرت هالجولة');
        _showResult(GameOutcome.loss, 0, 0);
      }
    } else {
      await widget.points.award(kChessDrawPoints, 'chess:draw');
      setState(() => _note = 'تعادل. +$kChessDrawPoints نقاط');
      _showResult(GameOutcome.draw, 1, kChessDrawPoints);
    }
  }

  void _showResult(GameOutcome outcome, int stars, int pts) {
    Sfx.instance.play(switch (outcome) {
      GameOutcome.win => 'win',
      GameOutcome.draw => 'draw',
      GameOutcome.loss => 'loss',
    });
    // A short beat so the mate is visible before the celebration.
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      showGameResult(
        context,
        outcome: outcome,
        stars: stars,
        points: pts,
        theme: ResultTheme.trophy,
        onRematch: _newRound,
      );
    });
  }

  Future<void> _engineMove() async {
    setState(() => _thinking = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      final san = await compute(_bestMoveFromFen, <String, Object>{
        'fen': _g.fen,
        'depth': _diffDepth[_diffKey] ?? 1,
      });
      if (!mounted) return;
      if (san != null && _g.move(san)) {
        Sfx.instance.play(san.contains('x') ? 'chess_capture' : 'chess_move');
        final last = _g.history.last.move;
        setState(() {
          _lastFrom = last.fromAlgebraic;
          _lastTo = last.toAlgebraic;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _note = 'المحرّك تعثّر: $e');
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
    await _finishIfOver();
  }

  /// Solid glyph with an outline: white pieces are white with a dark edge,
  /// black pieces are near-black with a light edge, so both read on any square.
  static Widget _pieceGlyph(String glyph, bool white) {
    final fill = white ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
    final edge = white ? const Color(0xFF111111) : const Color(0xFFE8E8E8);
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          glyph,
          style: TextStyle(
            fontSize: 26,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2
              ..color = edge,
          ),
        ),
        Text(glyph, style: TextStyle(fontSize: 26, color: fill)),
      ],
    );
  }

  static const _glyphs = {
    'p': '♟',
    'n': '♞',
    'b': '♝',
    'r': '♜',
    'q': '♛',
    'k': '♚',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('شطرنج'),
        actions: [
          IconButton(
            key: const Key('chess_new'),
            tooltip: 'جولة جديدة',
            onPressed: _newRound,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SurfaceCard(
              child: Row(
                children: [
                  Icon(Icons.memory_rounded, color: p.emerald, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'محرّك شطرنج محلي (قواعد كاملة + بحث ألفا-بيتا). '
                      'يشتغل على جهازك بدون موديل وبدون إنترنت.',
                      key: const Key('chess_honesty'),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final d in ChessDifficulty.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        key: Key('chess_diff_${d.name}'),
                        label: Text(_diffKeys[d.name]!),
                        selected: _diff == d,
                        onSelected: _thinking
                            ? null
                            : (_) {
                                setState(() => _diff = d);
                                _newRound();
                              },
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Text(
                _g.game_over
                    ? 'انتهت الجولة'
                    : (_g.turn == ch.Chess.WHITE
                          ? (_g.in_check
                                ? 'دورك (الأبيض) — كش!'
                                : 'دورك (الأبيض)')
                          : 'دور المحرّك...'),
                key: const Key('chess_turn'),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            // Chess boards have a fixed orientation: force LTR so the app's
            // RTL direction does not mirror the files (a1 must be bottom-left
            // from White's side).
            Directionality(
              textDirection: TextDirection.ltr,
              child: AspectRatio(
                aspectRatio: 1,
                child: SurfaceCard(
                  padding: const EdgeInsets.all(6),
                  child: GridView.builder(
                    key: const Key('chess_board'),
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 8,
                        ),
                    itemCount: 64,
                    itemBuilder: (context, i) {
                      final file = i % 8;
                      final rank = 8 - (i ~/ 8);
                      final sq = '${String.fromCharCode(97 + file)}$rank';
                      final piece = _g.get(sq);
                      final light = (file + rank) % 2 == 1;
                      final isTarget = _movesForSelected.any(
                        (m) => m['to'] == sq,
                      );
                      final isSel = _selected == sq;
                      final isLast = _lastFrom == sq || _lastTo == sq;
                      return GestureDetector(
                        key: Key('chess_cell_$sq'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tap(sq),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSel
                                ? p.emerald.withValues(alpha: 0.45)
                                : isTarget
                                ? p.amber.withValues(alpha: 0.35)
                                : isLast
                                ? p.indigo.withValues(alpha: 0.25)
                                : light
                                ? p.surfaceAlt
                                : p.surface,
                            border: Border.all(color: p.line, width: 0.5),
                          ),
                          child: Center(
                            child: piece == null
                                ? (isTarget
                                      ? Icon(
                                          Icons.circle,
                                          size: 10,
                                          color: p.amber,
                                        )
                                      : null)
                                : _pieceGlyph(
                                    _glyphs[piece.type == ch.Chess.PAWN
                                        ? 'p'
                                        : piece.type == ch.Chess.KNIGHT
                                        ? 'n'
                                        : piece.type == ch.Chess.BISHOP
                                        ? 'b'
                                        : piece.type == ch.Chess.ROOK
                                        ? 'r'
                                        : piece.type == ch.Chess.QUEEN
                                        ? 'q'
                                        : 'k']!,
                                    piece.color == ch.Chess.WHITE,
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_lastTap != null)
              Text(
                'لمسة: $_lastTap',
                key: const Key('chess_tap_echo'),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 11),
              ),
            if (_note.isNotEmpty)
              SurfaceCard(
                child: Text(
                  _note,
                  key: const Key('chess_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 14),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'الترقية بتصير وزير تلقائياً. القواعد من مكتبة chess (رخصة MIT) '
              'والذكاء محلي بالكامل.',
              key: const Key('chess_license'),
              style: TextStyle(color: p.muted, fontSize: 11.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
