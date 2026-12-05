import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/move_parse.dart';
import '../../services/games/xo_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

enum XoDifficulty { easy, medium, hard }

const _diffKeys = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _diffNotes = {
  'easy': 'الموديل يلعب، وبديل عشوائي إذا تعذّر',
  'medium': 'الموديل يلعب، وبديل ذكي إذا تعذّر',
  'hard': 'أفضل حركة محلياً (minimax) — لا يُهزم، يُلعب على الجهاز',
};

/// Tic-tac-toe against the installed on-device model (easy/medium) or local
/// best-move (hard). Offline only. The user is X and always starts.
class XoPage extends StatefulWidget {
  const XoPage({
    super.key,
    required this.points,
    required this.makeBrain,
    this.modelLabel,
  });

  final GamePoints points;

  /// Builds a brain for one model call (injected in tests).
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  /// Name of the installed model playing, shown honestly in the header.
  final String? modelLabel;

  @override
  State<XoPage> createState() => _XoPageState();
}

class _XoPageState extends State<XoPage> {
  XoGame _g = XoGame();
  XoDifficulty _diff = XoDifficulty.easy;
  bool _thinking = false;
  String _note = '';
  bool _awarded = false;
  GameBrain? _active;

  String get _diffKey => _diff.name;

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  void _newRound() {
    _active?.cancel();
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
      setState(() => _note = 'ربحت! +$pts نقطة');
    } else if (w == XoWinner.draw) {
      await widget.points.award(kXoDrawPoints, 'xo:draw');
      setState(() => _note = 'تعادل. +$kXoDrawPoints نقاط');
    } else {
      setState(() => _note = 'خسرت هالجولة. جرّب مرة ثانية');
    }
  }

  Future<void> _aiMove() async {
    setState(() => _thinking = true);
    try {
      if (_diff == XoDifficulty.hard) {
        // Honest hard mode: local best move, no model involved.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        setState(() => _g.play(xoBestMove(_g, 'O'), 'O'));
      } else {
        final move = await _modelMove();
        if (!mounted) return;
        setState(() => _g.play(move, 'O'));
      }
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
    await _finishIfOver();
  }

  /// Asks the model twice at most; then an announced honest fallback.
  Future<int> _modelMove() async {
    const system =
        'You are playing tic-tac-toe as O. The board cells are numbered 1-9 '
        'left to right, top to bottom. Reply with EXACTLY one tag: <<move n>> '
        'where n is a free cell number. No other words.';
    final prompt =
        'Board (numbers are free cells):\n${xoBoardForPrompt(_g)}\nYour move as O.';
    final brain = widget.makeBrain(
      temp: _diff == XoDifficulty.easy ? 0.9 : 0.3,
    );
    _active = brain;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        system,
        attempt == 0
            ? prompt
            : '$prompt\nYour last reply was unreadable. Reply with ONLY <<move n>>.',
      );
      final m = r.ok ? parseXoMove(r.text!) : null;
      if (m != null && _g.board[m] == '') return m;
      if (!mounted) return _fallbackMove();
    }
    return _fallbackMove(announce: true);
  }

  int _fallbackMove({bool announce = false}) {
    if (announce) {
      _note = _diff == XoDifficulty.easy
          ? 'الموديل ما قدر يلعب، لعبت عنه حركة عشوائية'
          : 'الموديل ما قدر يلعب، لعبت عنه أفضل حركة بسيطة';
    }
    return _diff == XoDifficulty.easy
        ? xoRandomMove(_g)
        : xoHeuristicMove(_g, 'O');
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
            widget.modelLabel == null
                ? 'ضد الموديل المنزّل على جهازك'
                : 'الخصم: ${widget.modelLabel} · أوفلاين',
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
              'رصيدك: ${widget.points.total} نقطة',
              key: const Key('xo_balance'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
