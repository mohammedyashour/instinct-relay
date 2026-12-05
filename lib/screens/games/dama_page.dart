import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/games/dama_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

enum DamaDifficulty { easy, medium, hard }

const _diffKeys = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _diffDepth = {'easy': 1, 'medium': 3, 'hard': 5};

/// ضاما (Arab/Turkish-style draughts) against a local hand-written engine.
/// Full rules: orthogonal moves, mandatory maximum captures, flying kings.
/// Honest labeling: no model involved; difficulty is alpha-beta depth.
class DamaPage extends StatefulWidget {
  const DamaPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<DamaPage> createState() => _DamaPageState();
}

class _DamaPageState extends State<DamaPage> {
  DamaGame _g = DamaGame();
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
      setState(() {
        _selected = i;
        _movesForSelected = [
          for (final m in legal)
            if (m.from == i) m,
        ];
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
    } else {
      setState(() => _note = 'خسر المحرّك المحلي هالجولة. جرّب مرة ثانية');
    }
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
                          border: Border.all(color: p.line, width: 0.5),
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
            if (_note.isNotEmpty)
              SurfaceCard(
                child: Text(
                  _note,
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
