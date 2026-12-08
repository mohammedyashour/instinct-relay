import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/xo_logic.dart';
import '../../theme/relay_scale.dart';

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
  // Session score for the score row (resets when the page is reopened).
  int _youWins = 0;
  int _draws = 0;
  int _aiWins = 0;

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
      setState(() {
        _youWins++;
        _note = 'ربحت! +$pts عملة';
      });
      _showResult(GameOutcome.win, _diff.index + 1, pts);
    } else if (w == XoWinner.draw) {
      await widget.points.award(kXoDrawPoints, 'xo:draw');
      setState(() {
        _draws++;
        _note = 'تعادل. +$kXoDrawPoints عملات';
      });
      _showResult(GameOutcome.draw, 1, kXoDrawPoints);
    } else {
      setState(() {
        _aiWins++;
        _note = 'خسرت هالجولة. جرّب مرة ثانية';
      });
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

  // ------------------------------------------------------------ design UI

  static const _ink = Color(0xFF0B4A38);

  Widget _img(String name, {double? w, double? h, BoxFit fit = BoxFit.contain, Widget? fallback}) {
    return Image.asset(
      'assets/images/design/$name.png',
      width: w,
      height: h,
      fit: fit,
      errorBuilder: (c, e, s) => fallback ?? SizedBox(width: w, height: h),
    );
  }

  Widget _avatar(String name, double d, double sc, {required IconData fallbackIcon}) {
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDDEBF7), width: 4 * sc),
        boxShadow: [BoxShadow(color: const Color(0x331E5AA8), blurRadius: 14 * sc)],
      ),
      padding: EdgeInsets.all(4 * sc),
      child: ClipOval(
        child: _img(name, fit: BoxFit.cover,
            fallback: Container(color: const Color(0xFF1B8F5A), child: Icon(fallbackIcon, color: Colors.white))),
      ),
    );
  }

  BoxDecoration _glass(double sc, double radius) => BoxDecoration(
    color: Colors.white.withValues(alpha: 0.9),
    borderRadius: BorderRadius.circular(radius * sc),
    border: Border.all(color: Colors.white, width: 2),
    boxShadow: [BoxShadow(color: const Color(0x1A1E5AA8), blurRadius: 22 * sc, offset: Offset(0, 8 * sc))],
  );

  Widget _header(double sc) {
    return Container(
      key: const Key('xo_header'),
      height: 208 * sc,
      decoration: _glass(sc, 40),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(left: (133 - 32 - 80) * sc, top: (160 - 52 - 80) * sc,
                child: _avatar('xo_boy', 160 * sc, sc, fallbackIcon: Icons.person_rounded)),
            Positioned(left: (676 - 32 - 80) * sc, top: (160 - 52 - 80) * sc,
                child: _avatar('xo_fox', 160 * sc, sc, fallbackIcon: Icons.pets_rounded)),
            Positioned(
              left: 0, width: (300 - 32) * sc, top: 44 * sc,
              child: Text('أنت', textAlign: TextAlign.right, textDirection: TextDirection.rtl,
                  style: TextStyle(fontSize: 36 * sc, fontWeight: FontWeight.w800, color: _ink)),
            ),
            Positioned(
              left: 0, width: (575 - 32) * sc, top: 44 * sc,
              child: Text('الوكيل', textAlign: TextAlign.right, textDirection: TextDirection.rtl,
                  style: TextStyle(fontSize: 36 * sc, fontWeight: FontWeight.w800, color: _ink)),
            ),
            Positioned(
              left: (403 - 32 - 55) * sc, width: 110 * sc, top: 60 * sc, height: 100 * sc,
              child: Row(
                children: [
                  Container(width: 2 * sc, height: 70 * sc, color: const Color(0xFFD5DEE6)),
                  Expanded(
                    child: Center(
                      child: Text('VS',
                          style: TextStyle(fontSize: 44 * sc, fontWeight: FontWeight.w900, color: const Color(0xFF8CA6C0))),
                    ),
                  ),
                  Container(width: 2 * sc, height: 70 * sc, color: const Color(0xFFD5DEE6)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _boardCard(double sc, bool over) {
    final winCells = _g.winningLine;
    const lefts = [35.0, 239.0, 442.0];
    const tops = [25.0, 226.0, 426.0];
    return Container(
      key: const Key('xo_board'),
      height: 646 * sc,
      decoration: _glass(sc, 64),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            for (var i = 0; i < 9; i++)
              Positioned(
                // Same orientation as the old RTL grid: cell 0 is top-right.
                left: lefts[2 - (i % 3)] * sc,
                top: tops[i ~/ 3] * sc,
                width: 190 * sc,
                height: 187 * sc,
                child: GestureDetector(
                  key: Key('xo_cell_$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _thinking || over ? null : () => _tap(i),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30 * sc),
                      color: const Color(0xFFEAF3FA),
                      border: Border.all(
                        color: winCells != null && winCells.contains(i)
                            ? const Color(0xFF1FA77D)
                            : const Color(0xFFDCE8F2),
                        width: winCells != null && winCells.contains(i) ? 5 * sc : 2,
                      ),
                    ),
                    child: _g.board[i] == ''
                        ? null
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              _img(
                                _g.board[i] == 'X' ? 'xo_x' : 'xo_o',
                                w: 140 * sc,
                                h: 140 * sc,
                                fallback: Icon(
                                  _g.board[i] == 'X' ? Icons.close_rounded : Icons.circle_outlined,
                                  size: 110 * sc,
                                  color: _g.board[i] == 'X' ? const Color(0xFF0E7C59) : const Color(0xFFF5B727),
                                ),
                              ),
                              // Invisible text keeps the mark readable for tests and screen readers.
                              Opacity(
                                opacity: 0,
                                child: Text(_g.board[i], style: const TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _turnPill(double sc, bool over) {
    late final Widget label;
    if (_thinking) {
      label = Text('يفكّر…', key: const Key('xo_thinking'),
          style: TextStyle(fontSize: 36 * sc, fontWeight: FontWeight.w800, color: _ink));
    } else if (over && _note.isNotEmpty) {
      label = Text(_note, key: const Key('xo_note'), maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 32 * sc, fontWeight: FontWeight.w800, color: _ink));
    } else {
      label = Text('دورك الآن',
          style: TextStyle(fontSize: 36 * sc, fontWeight: FontWeight.w800, color: _ink));
    }
    return Center(
      child: Container(
        key: const Key('xo_turn'),
        width: 385 * sc,
        height: 91 * sc,
        padding: EdgeInsets.symmetric(horizontal: 24 * sc),
        decoration: BoxDecoration(
          color: const Color(0xFFDDF6EA),
          borderRadius: BorderRadius.circular(46 * sc),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: const Color(0x1A1E5AA8), blurRadius: 14 * sc)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!over && !_thinking) ...[
              _img('xo_x', w: 56 * sc, h: 56 * sc,
                  fallback: Icon(Icons.close_rounded, color: const Color(0xFF0E7C59), size: 50 * sc)),
              SizedBox(width: 20 * sc),
            ],
            Flexible(child: label),
          ],
        ),
      ),
    );
  }

  Widget _scoreCol(double sc, String label, int value, Color bg, Color fg) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: TextStyle(fontSize: 26 * sc, fontWeight: FontWeight.w700, color: _ink)),
          SizedBox(height: 8 * sc),
          Container(
            width: 96 * sc,
            height: 50 * sc,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18 * sc)),
            child: Text('$value',
                style: TextStyle(fontSize: 32 * sc, fontWeight: FontWeight.w800, color: fg)),
          ),
        ],
      ),
    );
  }

  Widget _scoreRow(double sc) {
    return Container(
      key: const Key('xo_score'),
      height: 140 * sc,
      padding: EdgeInsets.symmetric(horizontal: 18 * sc),
      decoration: _glass(sc, 34),
      child: Row(
        // RTL: first child (you) on the right.
        children: [
          _avatar('xo_boy', 100 * sc, sc, fallbackIcon: Icons.person_rounded),
          _scoreCol(sc, 'أنت', _youWins, const Color(0xFFDDF6EA), _ink),
          Container(width: 2, height: 80 * sc, color: const Color(0xFFE1E8EE)),
          _scoreCol(sc, 'التعادل', _draws, const Color(0xFFEAEEF2), const Color(0xFF3C4A57)),
          Container(width: 2, height: 80 * sc, color: const Color(0xFFE1E8EE)),
          _scoreCol(sc, 'الوكيل', _aiWins, const Color(0xFFFFF1CC), const Color(0xFF7A5200)),
          _avatar('xo_fox', 100 * sc, sc, fallbackIcon: Icons.pets_rounded),
        ],
      ),
    );
  }

  Widget _prizePill(double sc) {
    final pts = kXoWinPoints[_diffKey] ?? 10;
    return Center(
      child: Container(
        key: const Key('xo_prize'),
        width: 385 * sc,
        height: 97 * sc,
        padding: EdgeInsets.symmetric(horizontal: 22 * sc),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(48 * sc),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE27A), Color(0xFFF5B727)],
          ),
          border: Border.all(color: const Color(0xFFFFF3B8), width: 3),
          boxShadow: [BoxShadow(color: const Color(0x40F5B727), blurRadius: 16 * sc, offset: Offset(0, 6 * sc))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('هذه الجولة بـ', style: TextStyle(fontSize: 22 * sc, color: const Color(0xFF5A3C00))),
                  Text('$pts نقطة',
                      style: TextStyle(fontSize: 40 * sc, fontWeight: FontWeight.w900, color: const Color(0xFF3A2400), height: 1.1)),
                ],
              ),
            ),
            _img('crown_coin', w: 84 * sc, h: 84 * sc,
                fallback: Icon(Icons.monetization_on_rounded, color: Colors.white, size: 70 * sc)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDifficulty() async {
    if (_thinking) return;
    final d = await showModalBottomSheet<XoDifficulty>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final d in XoDifficulty.values)
              ListTile(
                key: Key('xo_diff_${d.name}'),
                selected: d == _diff,
                title: Text('المستوى ${_diffKeys[d.name]!}'),
                subtitle: Text(_diffNotes[d.name]!, style: const TextStyle(fontSize: 12)),
                onTap: () => Navigator.pop(c, d),
              ),
          ],
        ),
      ),
    );
    if (d != null && d != _diff && mounted) {
      setState(() => _diff = d);
      _newRound();
    }
  }

  Widget _bottomRow(double sc) {
    return SizedBox(
      height: 93 * sc,
      child: Row(
        children: [
          Expanded(
            flex: 357,
            child: GestureDetector(
              key: const Key('xo_new'),
              onTap: _newRound,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(46 * sc),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF16A37A), Color(0xFF075C43)],
                  ),
                  border: Border.all(color: const Color(0xFF4FE0B0), width: 2),
                ),
                padding: EdgeInsets.symmetric(horizontal: 12 * sc),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.autorenew_rounded, color: Colors.white, size: 52 * sc),
                      SizedBox(width: 16 * sc),
                      Text('جولة جديدة',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 36 * sc, fontWeight: FontWeight.w800, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: 18 * sc),
          Expanded(
            flex: 362,
            child: GestureDetector(
              key: const Key('xo_diff_menu'),
              onTap: _pickDifficulty,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 26 * sc),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(46 * sc),
                  border: Border.all(color: const Color(0xFF1FA77D), width: 2),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.signal_cellular_alt_rounded, color: const Color(0xFF1FA77D), size: 46 * sc),
                      SizedBox(width: 14 * sc),
                      Text('المستوى ${_diffKeys[_diffKey]!}',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 30 * sc, fontWeight: FontWeight.w800, color: _ink)),
                      SizedBox(width: 10 * sc),
                      Icon(Icons.keyboard_arrow_down_rounded, color: _ink, size: 46 * sc),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.relayScale;
    final over = _g.winner != XoWinner.none;
    return Scaffold(
      backgroundColor: RelayDesign.skyMid,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [RelayDesign.skyTop, RelayDesign.skyMid, RelayDesign.skyBottom],
          ),
        ),
        child: SafeArea(
          child: ListView(
            cacheExtent: 5000,
            padding: EdgeInsets.fromLTRB(32 * sc, 14 * sc, 32 * sc, 24 * sc),
            children: [
              _header(sc),
              SizedBox(height: 18 * sc),
              _boardCard(sc, over),
              SizedBox(height: 18 * sc),
              _turnPill(sc, over),
              SizedBox(height: 18 * sc),
              _scoreRow(sc),
              SizedBox(height: 14 * sc),
              _prizePill(sc),
              SizedBox(height: 18 * sc),
              _bottomRow(sc),
              SizedBox(height: 14 * sc),
              Text(
                'الخصم: محرّك محلي سريع · أوفلاين بدون موديل',
                key: const Key('xo_opponent'),
                textAlign: TextAlign.center,
                style: TextStyle(color: RelayDesign.bodyInk, fontSize: 22 * sc),
              ),
              Padding(
                padding: EdgeInsets.only(top: 4 * sc),
                child: Text(
                  _diffNotes[_diffKey]!,
                  key: const Key('xo_diff_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: RelayDesign.bodyInk, fontSize: 20 * sc),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: 4 * sc),
                child: Text(
                  'رصيدك: ${GameCoins.shared.balance} عملة',
                  key: const Key('xo_balance'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: RelayDesign.bodyInk, fontSize: 20 * sc),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
