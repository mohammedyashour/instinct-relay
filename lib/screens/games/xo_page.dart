import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/xo_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

enum XoDifficulty { easy, medium, hard }

const _diffKeys = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _diffNotes = {
  'easy': 'حركات عشوائية محلية — خفيفة وسريعة',
  'medium': 'قواعد بسيطة محلية: يكسب إذا قدر ويسدّ عليك',
  'hard': 'أفضل حركة محلياً (minimax) — لا يُهزم، يُلعب على الجهاز',
};

/// Tic-tac-toe against a fast local engine on every difficulty (random,
/// heuristics, minimax). No model inference at all, so turns are instant.
/// Offline only. The user is X and always starts.
class XoPage extends StatefulWidget {
  const XoPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<XoPage> createState() => _XoPageState();
}

class _XoPageState extends State<XoPage> {
  XoGame _g = XoGame();
  XoDifficulty _diff = XoDifficulty.easy;
  bool _thinking = false;
  String _note = '';
  bool _awarded = false;

  String get _diffKey => _diff.name;

  void _newRound() {
    setState(() {
      _g = XoGame();
      _thinking = false;
      _note = '';
      _awarded = false;
    });
  }

  Future<void> _tap(int i) async {
    if (_thinking || _g.winner != XoWinner.none || _g.board[i] != '') return;
    setState(() {
      _g.play(i, 'X');
      _note = '';
    });
    Sfx.instance.play('xo_tap');
    await _finishIfOver();
    if (_g.winner == XoWinner.none) await _aiMove();
  }

  Future<void> _finishIfOver() async {
    final w = _g.winner;
    if (w == XoWinner.none || _awarded) return;
    _awarded = true;
    if (w == XoWinner.x) {
      final pts = kXoWinPoints[_diffKey] ?? 10;
      await widget.points.award(pts, 'xo:$_diffKey');
      setState(() => _note = 'ربحت! +$pts عملة');
      _showResult(GameOutcome.win, _diff.index + 1, pts);
    } else if (w == XoWinner.draw) {
      await widget.points.award(kXoDrawPoints, 'xo:draw');
      setState(() => _note = 'تعادل. +$kXoDrawPoints عملات');
      _showResult(GameOutcome.draw, 1, kXoDrawPoints);
    } else {
      setState(() => _note = 'خسرت هالجولة. جرّب مرة ثانية');
      _showResult(GameOutcome.loss, 0, 0);
    }
  }

  void _showResult(GameOutcome outcome, int stars, int pts) {
    Sfx.instance.play(switch (outcome) {
      GameOutcome.win => 'win',
      GameOutcome.draw => 'draw',
      GameOutcome.loss => 'loss',
    });
    // A short beat so the winning line is visible before the celebration.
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

  Future<void> _aiMove() async {
    setState(() => _thinking = true);
    try {
      // short beat so the turn is visible; the engine itself is instant
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
      final move = switch (_diff) {
        XoDifficulty.easy => xoRandomMove(_g),
        XoDifficulty.medium => xoHeuristicMove(_g, 'O'),
        XoDifficulty.hard => xoBestMove(_g, 'O'),
      };
      setState(() => _g.play(move, 'O'));
      Sfx.instance.play('xo_tap');
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
    await _finishIfOver();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final over = _g.winner != XoWinner.none;
    final winCells = _g.winningLine;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('إكس أو'),
        actions: [
          IconButton(
            key: const Key('xo_new'),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'جولة جديدة',
            onPressed: _newRound,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'الخصم: محرّك محلي سريع · أوفلاين بدون موديل',
            key: const Key('xo_opponent'),
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final d in XoDifficulty.values) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      key: Key('xo_diff_${d.name}'),
                      label: Text(_diffKeys[d.name]!),
                      selected: _diff == d,
                      onSelected: _thinking
                          ? null
                          : (_) {
                              if (_diff != d) {
                                setState(() => _diff = d);
                                _newRound();
                              }
                            },
                    ),
                  ),
                ),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Text(
              _diffNotes[_diffKey]!,
              key: const Key('xo_diff_note'),
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
          ),
          Center(
            child: SizedBox(
              width: 300,
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var i = 0; i < 9; i++)
                    SurfaceCard(
                      key: Key('xo_cell_$i'),
                      padding: EdgeInsets.zero,
                      margin: EdgeInsets.zero,
                      borderColor: winCells != null && winCells.contains(i)
                          ? p.emerald
                          : null,
                      onTap: _thinking || over ? null : () => _tap(i),
                      child: Center(
                        child: Text(
                          _g.board[i],
                          style: TextStyle(
                            color: _g.board[i] == 'X' ? p.emerald : p.amber,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_thinking)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.emerald,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'يفكّر…',
                  key: const Key('xo_thinking'),
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ],
            ),
          if (_note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  _note,
                  key: const Key('xo_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 13.5),
                ),
              ),
            ),
          if (over) ...[
            const SizedBox(height: 14),
            Center(
              child: FilledButton.icon(
                key: const Key('xo_again'),
                onPressed: _newRound,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('جولة جديدة'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Center(
            child: Text(
              'رصيدك: ${GameCoins.shared.balance} عملة',
              key: const Key('xo_balance'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
