import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/games/penalty_logic.dart';
import '../../services/sfx.dart';
import '../../services/shop.dart';
import '../../theme/app_theme.dart';
import '../../widgets/fanak_mascot.dart';
import '../shop_page.dart';
import 'widgets/game_result_dialog.dart';

const _diffLabels = {
  PenaltyDifficulty.easy: 'سهل',
  PenaltyDifficulty.medium: 'متوسط',
  PenaltyDifficulty.hard: 'صعب',
};

enum _Phase { idle, aiming, flight, keeperReady, over }

/// "ضربات الجزاء": best-of-5 shootout against a keeper AI. Swipe to shoot,
/// swipe to dive. Plain CustomPainter, no physics engine, fully offline.
class PenaltyPage extends StatefulWidget {
  const PenaltyPage({
    super.key,
    required this.points,
    this.random,
    this.clock,
    this.dropGoldenBox = true,
  });

  final GamePoints points;
  final Random? random;
  final DateTime Function()? clock;

  /// Test seam: skip the box animation after a golden win.
  final bool dropGoldenBox;

  @override
  State<PenaltyPage> createState() => _PenaltyPageState();
}

class _PenaltyPageState extends State<PenaltyPage>
    with SingleTickerProviderStateMixin {
  late final Random _rng = widget.random ?? Random();
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  PenaltyStats? _stats;
  PenaltyDifficulty _diff = PenaltyDifficulty.easy;
  PenaltyDifficulty _suggested = PenaltyDifficulty.easy;
  PenaltyMatch _m = PenaltyMatch();
  _Phase _phase = _Phase.idle;
  bool _golden = false;
  String _note = '';
  Shot? _shot; // the kick in the air
  Shot? _pendingAi; // the AI's next kick (its run-up leans to tellCol)
  int? _dive; // where the keeper went (AI keeper) or the player dived
  ShotResult? _result;
  bool _playerKicking = true;
  Offset? _dragStart;
  Offset? _dragNow;
  final List<int> _diveHabit = List.filled(kPenaltyZones, 0);

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    PenaltyStats.load().then((s) {
      if (!mounted) return;
      setState(() {
        _stats = s;
        _suggested = suggestDifficulty(s.recent);
        _diff = _suggested;
      });
    });
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  void _start() {
    final stats = _stats;
    setState(() {
      _m = PenaltyMatch();
      _golden = stats != null && stats.goldenAvailable(_now);
      _note = '';
      _result = null;
      _shot = null;
      _dive = null;
    });
    if (_golden) stats!.markGoldenUsed(_now); // can't re-roll by quitting
    Sfx.instance.play('pen_whistle');
    _nextTurn();
  }

  void _nextTurn() {
    if (_m.isOver) {
      _finish();
      return;
    }
    final player = _m.nextRole == PenaltyRole.player;
    setState(() {
      _playerKicking = player;
      _phase = player ? _Phase.aiming : _Phase.keeperReady;
      _pendingAi = player ? null : aiShot(_diff, _diveHabit, _rng);
      _shot = null;
      _dive = null;
      _result = null;
      _dragStart = _dragNow = null;
      _note = player
          ? 'اسحب لتسدّد'
          : 'اسحب لتتصدّى. شوف وين يميل الضارب';
    });
  }

  // ---------- gestures ----------

  /// Swipe -> shot. Longer flick = more power = higher ball; a short flick
  /// is a low ground shot.
  Shot _shotFromSwipe(Offset d, Size field) {
    final len = d.distance;
    final power = flickPower(len, field.height);
    final x = len < 1 ? 0.0 : d.dx / len;
    final col = x < -0.25 ? 0 : (x > 0.25 ? 2 : 1);
    final row = power >= 0.45 ? 0 : 1;
    return Shot(zone: zoneOf(col, row), power: power);
  }

  /// Dive swipe -> goal zone (same mapping, direction decides the corner).
  int _diveFromSwipe(Offset d) {
    final len = d.distance;
    final x = len < 1 ? 0.0 : d.dx / len;
    final col = x < -0.25 ? 0 : (x > 0.25 ? 2 : 1);
    final row = d.dy < 0 ? 0 : 1; // up = high
    return zoneOf(col, row);
  }

  void _panStart(DragStartDetails d) {
    if (_phase != _Phase.aiming && _phase != _Phase.keeperReady) return;
    setState(() => _dragStart = _dragNow = d.localPosition);
  }

  void _panUpdate(DragUpdateDetails d) {
    if (_dragStart == null) return;
    setState(() => _dragNow = d.localPosition);
  }

  void _panEnd(DragEndDetails d, Size field) {
    final a = _dragStart, b = _dragNow;
    _dragStart = _dragNow = null;
    if (a == null || b == null) return;
    final delta = b - a;
    if (delta.distance < 24) {
      setState(() {}); // too short: ignore
      return;
    }
    if (_phase == _Phase.aiming) {
      _kick(_shotFromSwipe(Offset(delta.dx, -delta.dy), field), null);
    } else if (_phase == _Phase.keeperReady) {
      final dive = _diveFromSwipe(delta);
      _diveHabit[dive]++;
      _kick(_pendingAi ?? aiShot(_diff, _diveHabit, _rng), dive);
    }
  }

  /// [playerDive] is set when the player is the keeper.
  void _kick(Shot shot, int? playerDive) {
    final winRate = winRateOf(_stats?.recent ?? const []);
    final int? dive =
        playerDive ??
        keeperDive(shot, _diff, winRate, _rng.nextDouble(), _rng.nextDouble());
    final res = resolveShot(shot, dive, _rng.nextDouble());
    setState(() {
      _phase = _Phase.flight;
      _shot = shot;
      _dive = dive;
      _result = res;
      _note = '';
    });
    Sfx.instance.play('pen_kick');
    _flight.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      _land(res);
    });
  }

  bool get _fooled {
    final sh = _shot;
    return sh?.tellCol != null && sh!.tellCol != zoneCol(sh.zone);
  }

  void _land(ShotResult res) {
    final scored = res == ShotResult.goal;
    _m.record(_playerKicking ? PenaltyRole.player : PenaltyRole.keeper, scored);
    Sfx.instance.play(switch (res) {
      ShotResult.goal => 'pen_swish',
      ShotResult.save => 'pen_aww',
      _ => 'pen_aww',
    });
    setState(() {
      _note = switch (res) {
        ShotResult.goal => _playerKicking
            ? 'هدف!'
            : (_fooled ? 'دخل الهدف. الضارب خدعك!' : 'دخل الهدف'),
        ShotResult.save => _playerKicking ? 'تصدّى الحارس' : 'صدّيتها!',
        ShotResult.post => 'القائم! تعتبر ضائعة',
        ShotResult.miss => 'طارت برّا',
      };
    });
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) _nextTurn();
    });
  }

  // ---------- end of match ----------

  Future<void> _finish() async {
    setState(() => _phase = _Phase.over);
    final won = _m.playerWon;
    final coins = penaltyCoins(_diff, _m);
    if (coins > 0) await widget.points.award(coins, 'penalty:${_diff.name}');
    await _stats?.recordMatch(won, _now);
    if (!mounted) return;
    setState(() {
      _suggested = suggestDifficulty(_stats?.recent ?? const []);
      _note = won
          ? (_m.perfect ? 'مثالي 5/5! +$coins عملة' : 'ربحت! +$coins عملة')
          : 'خسرت المباراة. جرّب مرة ثانية';
    });
    Sfx.instance.play(won ? 'pen_cheer' : 'loss');
    // Golden win: award FIRST (saved), animate second.
    ChestReward? box;
    if (won && _golden) {
      box = await ShopStore.instance.grantChest(
        kChestCatalog.first,
        random: _rng,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await showGameResult(
      context,
      outcome: won ? GameOutcome.win : GameOutcome.loss,
      stars: won ? (_m.perfect ? 3 : _diff.index + 1) : 0,
      points: coins,
      theme: ResultTheme.fox,
      onRematch: () => setState(() => _phase = _Phase.idle),
    );
    if (box != null && widget.dropGoldenBox && mounted) {
      await showChestReveal(context, kChestCatalog.first, box);
    }
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stats = _stats;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('ضربات الجزاء'),
      ),
      body: Column(
        children: [
          _scoreBar(p),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final size = Size(c.maxWidth, c.maxHeight);
                return GestureDetector(
                  key: const Key('pen_field'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _panStart,
                  onPanUpdate: _panUpdate,
                  onPanEnd: (d) => _panEnd(d, size),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _flight,
                          builder: (context, _) => CustomPaint(
                            painter: _FieldPainter(
                              t: _flight.value,
                              shot: _shot,
                              dive: _dive,
                              result: _result,
                              dragStart: _dragStart,
                              dragNow: _dragNow,
                              inFlight: _phase == _Phase.flight,
                              playerKicking: _playerKicking,
                              tellCol: _phase == _Phase.keeperReady
                                  ? _pendingAi?.tellCol
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      _keeper(size),
                      if (_phase == _Phase.idle) _startCard(p, stats),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              _note,
              key: const Key('pen_note'),
              style: TextStyle(
                color: p.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keeper(Size size) {
    final goal = _goalRect(size);
    final home = goal.center + Offset(0, goal.height * 0.18);
    var at = home;
    if (_phase == _Phase.flight && _dive != null) {
      final target = _zoneCenter(goal, _dive!);
      at = Offset.lerp(home, target, Curves.easeOut.transform(_flight.value))!;
    }
    const s = 78.0;
    return AnimatedBuilder(
      animation: _flight,
      builder: (context, _) => Positioned(
        left: at.dx - s / 2,
        top: at.dy - s / 2,
        child: const IgnorePointer(
          child: SizedBox(
            key: Key('pen_keeper'),
            width: s,
            height: s,
            child: FanakMascot(size: s, useOutfit: false),
          ),
        ),
      ),
    );
  }

  Widget _scoreBar(RelayPalette p) {
    Widget dots(List<bool> kicks) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max(PenaltyConfig.roundsPerSide, kicks.length); i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < kicks.length && kicks[i]
                  ? p.emerald
                  : Colors.transparent,
              border: Border.all(
                color: i < kicks.length
                    ? (kicks[i] ? p.emerald : p.danger)
                    : p.line,
                width: 2,
              ),
            ),
          ),
      ],
    );
    final stake = PenaltyConfig.winCoins[_diff]!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  Text('أنت', style: TextStyle(color: p.muted, fontSize: 12)),
                  dots(_m.playerKicks),
                ],
              ),
              Text(
                '${_m.playerGoals} - ${_m.aiGoals}',
                key: const Key('pen_score'),
                style: TextStyle(
                  color: p.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Column(
                children: [
                  Text('فنك', style: TextStyle(color: p.muted, fontSize: 12)),
                  dots(_m.aiKicks),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              Chip(
                key: const Key('pen_stake'),
                visualDensity: VisualDensity.compact,
                label: Text(
                  'الفوز حتى $stake عملة (5/5 ×${PenaltyConfig.perfectMultiplier})',
                ),
              ),
              if (_golden)
                Chip(
                  key: const Key('pen_golden'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: const Color(0xFFFFE082),
                  label: const Text('⭐ الجولة الذهبية: فوزك اليوم بيجيبلك صندوق'),
                ),
              if (_m.suddenDeath)
                const Chip(
                  key: Key('pen_sudden'),
                  visualDensity: VisualDensity.compact,
                  label: Text('ركلات ترجيح مفاجئة'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _startCard(RelayPalette p, PenaltyStats? stats) {
    final goldenReady = stats != null && stats.goldenAvailable(_now);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (final d in PenaltyDifficulty.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        key: Key('pen_diff_${d.name}'),
                        label: Text(_diffLabels[d]!),
                        selected: _diff == d,
                        onSelected: (_) => setState(() => _diff = d),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'المقترح لك: ${_diffLabels[_suggested]}',
              key: const Key('pen_suggest'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            if (stats != null)
              Text(
                'أفضل سلسلة فوز: ${stats.bestStreak}',
                key: const Key('pen_best'),
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            if (goldenReady)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '⭐ الجولة الذهبية جاهزة: فوزك فيها بيجيبلك صندوق',
                  key: Key('pen_golden_ready'),
                ),
              ),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('pen_start'),
              onPressed: _start,
              child: const Text('ابدأ المباراة'),
            ),
          ],
        ),
      ),
    );
  }
}

Rect _goalRect(Size s) => Rect.fromLTRB(
  s.width * 0.10,
  s.height * 0.08,
  s.width * 0.90,
  s.height * 0.40,
);

Offset _zoneCenter(Rect goal, int z) => Offset(
  goal.left + goal.width * (zoneCol(z) + 0.5) / 3,
  goal.top + goal.height * (zoneRow(z) + 0.5) / 2,
);

class _FieldPainter extends CustomPainter {
  _FieldPainter({
    required this.t,
    required this.shot,
    required this.dive,
    required this.result,
    required this.dragStart,
    required this.dragNow,
    required this.inFlight,
    required this.playerKicking,
    this.tellCol,
  });

  /// Run-up lean of the AI shooter (0 left, 1 centre, 2 right), a clue.
  final int? tellCol;

  final double t;
  final Shot? shot;
  final int? dive;
  final ShotResult? result;
  final Offset? dragStart;
  final Offset? dragNow;
  final bool inFlight;
  final bool playerKicking;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8ED1F5), Color(0xFF3FA34D), Color(0xFF2E7D32)],
          stops: [0, 0.38, 1],
        ).createShader(Offset.zero & size),
    );
    final goal = _goalRect(size);
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final net = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    for (var i = 1; i < 12; i++) {
      final x = goal.left + goal.width * i / 12;
      canvas.drawLine(Offset(x, goal.top), Offset(x, goal.bottom), net);
    }
    for (var j = 1; j < 6; j++) {
      final y = goal.top + goal.height * j / 6;
      canvas.drawLine(Offset(goal.left, y), Offset(goal.right, y), net);
    }
    canvas.drawRect(goal, line);
    final spot = Offset(size.width * 0.5, size.height * 0.82);
    canvas.drawCircle(spot.translate(0, 6), 5, Paint()..color = Colors.black26);
    // ball
    var ball = spot;
    var r = 14.0;
    if (tellCol != null) {
      // Column highlight in the goal + a clear run-up arrow with a head.
      final col = Rect.fromLTRB(
        goal.left + goal.width * tellCol! / 3,
        goal.top,
        goal.left + goal.width * (tellCol! + 1) / 3,
        goal.bottom,
      );
      canvas.drawRect(col, Paint()..color = const Color(0x44FFEB3B));
      final dir = (tellCol! - 1).toDouble();
      final from = spot.translate(0, 84);
      final tip = from.translate(dir * 46, -46);
      final arrow = Paint()
        ..color = Colors.amberAccent
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(from, tip, arrow);
      final ang = atan2(tip.dy - from.dy, tip.dx - from.dx);
      for (final da in [2.6, -2.6]) {
        canvas.drawLine(
          tip,
          tip + Offset(cos(ang + da), sin(ang + da)) * 18,
          arrow,
        );
      }
      ball = spot.translate(dir * size.width * 0.08, 0);
    }
    if (inFlight && shot != null) {
      var target = _zoneCenter(goal, shot!.zone);
      if (result == ShotResult.miss) {
        target = Offset(target.dx, goal.top - goal.height * 0.25);
      } else if (result == ShotResult.post) {
        target = Offset(
          zoneCol(shot!.zone) == 0 ? goal.left : goal.right,
          goal.top,
        );
      }
      final k = Curves.easeOut.transform(t);
      ball = Offset.lerp(spot, target, k)!;
      r = 14 - 6 * k;
      // shadow on the grass under the flying ball
      final ground = Offset.lerp(spot, Offset(target.dx, spot.dy - 40), k)!;
      canvas.drawOval(
        Rect.fromCenter(
          center: ground.translate(0, 10),
          width: r * 2.2,
          height: r * 0.7,
        ),
        Paint()..color = Colors.black38,
      );
    }
    canvas.drawCircle(ball, r, Paint()..color = Colors.white);
    canvas.drawCircle(
      ball,
      r,
      Paint()
        ..color = Colors.black87
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // aim arrow + power meter
    if (dragStart != null && dragNow != null && playerKicking) {
      final d = dragNow! - dragStart!;
      final power =
          flickPower(d.distance, size.height) / PenaltyConfig.maxPower;
      canvas.drawLine(
        spot,
        spot + d,
        Paint()
          ..color = Color.lerp(Colors.yellow, Colors.red, power)!
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      final bar = Rect.fromLTWH(16, size.height - 24, size.width - 32, 10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(5)),
        Paint()..color = Colors.black26,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bar.left, bar.top, bar.width * power, bar.height),
          const Radius.circular(5),
        ),
        Paint()..color = Color.lerp(Colors.yellow, Colors.red, power)!,
      );
    } else if (dragStart != null && dragNow != null) {
      canvas.drawLine(
        dragStart!,
        dragNow!,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => true;
}
