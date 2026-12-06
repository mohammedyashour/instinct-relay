import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/games/dama_logic.dart';
import '../../theme/app_theme.dart';
import '../../services/sfx.dart';
import '../../widgets/ui_kit.dart';
import 'widgets/game_result_dialog.dart';

enum DamaDifficulty { easy, medium, hard }

const _diffKeys = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _diffDepth = {'easy': 1, 'medium': 3, 'hard': 5};
const _diffStars = {'easy': 1, 'medium': 2, 'hard': 3};

/// ضاما (Arab/Turkish-style draughts) against a local hand-written engine.
/// Full rules: orthogonal moves, mandatory maximum captures, flying kings.
/// Honest labeling: no model involved; difficulty is alpha-beta depth.
class DamaPage extends StatefulWidget {
  const DamaPage({super.key, required this.points, this.initialGame});

  final GamePoints points;

  /// Test seam: start from a prepared position.
  final DamaGame? initialGame;

  @override
  State<DamaPage> createState() => _DamaPageState();
}

class _DamaPageState extends State<DamaPage> {
  late DamaGame _g = widget.initialGame ?? DamaGame();
  DamaDifficulty _diff = DamaDifficulty.easy;
  bool _thinking = false;
  String _note = '';
  bool _awarded = false;
  int? _selected;
  List<DamaMove> _movesForSelected = const [];
  DamaMove? _lastMove;

  String get _diffKey => _diff.name;

  void _newRound() {
    setState(() {
      _g = DamaGame();
      _thinking = false;
      _note = '';
      _awarded = false;
      _selected = null;
      _movesForSelected = const [];
      _lastMove = null;
    });
  }

  /// Squares of white pieces that MUST move now because a capture exists
  /// (mandatory capture: no other piece may move, kings included).
  Set<int> get _mustCapture {
    if (_g.winner != 0 || _g.turn != 1) return const {};
    final legal = _g.legalMoves(1);
    if (!legal.any((m) => m.isCapture)) return const {};
    return {for (final m in legal) m.from};
  }

  void _tap(int i) {
    if (_thinking || _g.winner != 0 || _g.turn != 1) return;
    final p = _g.board[i];
    if (_selected != null) {
      DamaMove? chosen;
      for (final m in _movesForSelected) {
        if (m.to == i) chosen = m;
      }
      if (chosen != null) {
        _playUser(chosen);
        return;
      }
    }
    if (p > 0) {
      final legal = _g.legalMoves(1);
      final mine = [
        for (final m in legal)
          if (m.from == i) m,
      ];
      final forced = legal.any((m) => m.isCapture);
      setState(() {
        _selected = i;
        _movesForSelected = mine;
        if (mine.isEmpty) {
          _note = forced
              ? 'الأكل إجباري: لازم تاكل بالقطعة اللي حولها إطار ذهبي، '
                    'وما بتقدر تحرّك غيرها (حتى القلاع)'
              : 'هالقطعة ما إلها حركة الآن';
        } else {
          _note = '';
        }
      });
    } else {
      setState(() {
        _selected = null;
        _movesForSelected = const [];
      });
    }
  }

  Future<void> _playUser(DamaMove m) async {
    setState(() {
      _g.apply(m);
      _lastMove = m;
      _selected = null;
      _movesForSelected = const [];
      _note = '';
    });
    await _finishIfOver();
    if (_g.winner == 0) await _engineMove();
  }

  Future<void> _finishIfOver() async {
    final w = _g.winner;
    if (w == 0 || _awarded) return;
    _awarded = true;
    if (w == 1) {
      final pts = kDamaWinPoints[_diffKey] ?? 20;
      await widget.points.award(pts, 'dama:$_diffKey');
      setState(() => _note = 'ربحت! +$pts نقطة');
      _showResult(GameOutcome.win, _diffStars[_diffKey] ?? 1, pts);
    } else {
      setState(() => _note = 'خسرت هالجولة. جرّب مرة ثانية');
      _showResult(GameOutcome.loss, 0, 0);
    }
  }

  void _showResult(GameOutcome outcome, int stars, int pts) {
    Sfx.instance.play(outcome == GameOutcome.win ? 'win' : 'loss');
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      showGameResult(
        context,
        outcome: outcome,
        stars: stars,
        points: pts,
        theme: ResultTheme.fox,
        onRematch: _newRound,
      );
    });
  }

  Future<void> _engineMove() async {
    setState(() => _thinking = true);
    try {
      // depth 5 can take a moment on a phone; let the frame paint first
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      final m = damaBestMove(_g, -1, _diffDepth[_diffKey] ?? 1);
      if (m != null) {
        setState(() {
          _g.apply(m);
          _lastMove = m;
        });
      }
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
    await _finishIfOver();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = _g.winner;
    final mustCapture = _mustCapture;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('ضاما'),
        actions: [
          IconButton(
            key: const Key('dama_new'),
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
                      'محرّك ضاما محلي بقواعد كاملة (أكل إجباري بأكبر عدد، '
                      'قلعة طيّارة) وبحث ألفا-بيتا. يشتغل على جهازك بدون '
                      'موديل وبدون إنترنت.',
                      key: const Key('dama_honesty'),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final d in DamaDifficulty.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        key: Key('dama_diff_${d.name}'),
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    w != 0
                        ? (w == 1 ? 'انتهت: ربحت' : 'انتهت: خسرت')
                        : (_g.turn == 1 ? 'دورك (الأبيض)' : 'دور المحرّك...'),
                    key: const Key('dama_turn'),
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'أنت ${_g.count(1)} · المحرّك ${_g.count(-1)}',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AspectRatio(
              aspectRatio: 1,
              child: SurfaceCard(
                padding: const EdgeInsets.all(6),
                child: GridView.builder(
                  key: const Key('dama_board'),
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                  ),
                  itemCount: 64,
                  itemBuilder: (context, i) {
                    final piece = _g.board[i];
                    final light = (DamaGame.row(i) + DamaGame.col(i)) % 2 == 0;
                    final isTarget = _movesForSelected.any((m) => m.to == i);
                    final isSel = _selected == i;
                    final must = mustCapture.contains(i);
                    final isLast =
                        _lastMove != null &&
                        (_lastMove!.from == i || _lastMove!.to == i);
                    return GestureDetector(
                      key: Key('dama_cell_$i'),
                      onTap: () => _tap(i),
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
                          border: must
                              ? Border.all(color: p.amber, width: 2.5)
                              : Border.all(color: p.line, width: 0.5),
                        ),
                        child: Center(
                          child: piece == 0
                              ? (isTarget
                                    ? Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: p.amber,
                                      )
                                    : null)
                              : _Piece(piece: piece, p: p),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_note.isNotEmpty || mustCapture.isNotEmpty)
              SurfaceCard(
                child: Text(
                  _note.isNotEmpty
                      ? _note
                      : 'الأكل إجباري: لازم تاكل بالقطعة اللي حولها إطار ذهبي',
                  key: const Key('dama_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 14),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'الأكل إجباري وبأكبر عدد ممكن. القطعة توصل آخر صف بتصير قلعة '
              'وبتمشي أي مسافة.',
              style: TextStyle(color: p.muted, fontSize: 11.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({required this.piece, required this.p});

  final int piece;
  final RelayPalette p;

  @override
  Widget build(BuildContext context) {
    final white = piece > 0;
    final king = piece.abs() == 2;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: white ? p.emerald : p.ink,
        border: Border.all(color: p.canvas, width: 1.5),
      ),
      child: king
          ? Icon(
              Icons.star_rounded,
              size: 16,
              color: white ? p.canvas : p.amber,
            )
          : null,
    );
  }
}
