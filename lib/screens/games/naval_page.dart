import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/game_points.dart';
import '../../services/games/naval_logic.dart';
import '../../services/sfx.dart';
import '../../services/shop.dart';
import '../../theme/app_theme.dart';
import '../shop_page.dart';
import 'widgets/game_result_dialog.dart';

const _diffLabels = {
  NavalDifficulty.easy: 'سهل',
  NavalDifficulty.medium: 'متوسط',
  NavalDifficulty.hard: 'صعب',
};

enum _Phase { hub, intro, playerTurn, busy, over }

enum _Mode { move, fire }

enum _Anim { none, sail, fire }

/// "معركة السفن": turn-based hex naval duel vs a pirate AI. Plain
/// CustomPainter, no engine, fully offline. Leaving mid-match = abandoned
/// (no coins, nothing recorded, no save/resume).
class NavalPage extends StatefulWidget {
  const NavalPage({
    super.key,
    required this.points,
    this.random,
    this.clock,
    this.dropPirateBox = true,
  });

  final GamePoints points;
  final Random? random;
  final DateTime Function()? clock;

  /// Test seam: skip the box animation after a pirate-week win.
  final bool dropPirateBox;

  @override
  State<NavalPage> createState() => _NavalPageState();
}

class _NavalPageState extends State<NavalPage>
    with SingleTickerProviderStateMixin {
  late final Random _rng = widget.random ?? Random();
  late final AnimationController _anim = AnimationController(vsync: this);
  NavalStats? _stats;
  NavalDifficulty _diff = NavalDifficulty.easy;
  NavalMatch? _m;
  _Phase _phase = _Phase.hub;
  _Mode _mode = _Mode.move;
  String _banner = '';

  // current animation
  _Anim _kind = _Anim.none;
  Side _side = Side.player;
  Hex _from = const Hex(0, 0);
  Hex _to = const Hex(0, 0);
  bool _hit = false;
  bool _sank = false;
  double _playerAngle = -pi / 2; // facing up
  double _enemyAngle = pi / 2; // facing down
  int _actions = 0; // the player's actions this match
  int _dmgDealt = 0;
  int _dmgTaken = 0;
  bool _disposed = false;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    NavalStats.load().then((s) async {
      // self-heal: unlock every skin the best streak already earned
      for (final k in s.earnedSkins()) {
        await ShopStore.instance.unlockShipSkin(k.id);
      }
      if (mounted) setState(() => _stats = s);
    });
  }

  @override
  void dispose() {
    _disposed = true;
    Sfx.instance.stopLoop();
    _anim.dispose();
    super.dispose();
  }

  /// First few matches: hint line + red markers on cells in the pirate's lines.
  bool get _tutorial => (_stats?.matches ?? 99) < NavalConfig.tutorialMatches;

  bool get _inMatch =>
      _phase == _Phase.intro ||
      _phase == _Phase.playerTurn ||
      _phase == _Phase.busy;

  ShipSkin get _skin => kShipSkins.firstWhere(
    (s) => s.id == ShopStore.instance.shipSkin,
    orElse: () => kShipSkins.first,
  );

  // ---------- flow ----------

  Future<void> _start() async {
    final m = NavalMatch.create(_rng);
    setState(() {
      _m = m;
      _phase = _Phase.intro;
      _mode = _Mode.move;
      _kind = _Anim.none;
      _playerAngle = -pi / 2;
      _enemyAngle = pi / 2;
      _dmgDealt = _dmgTaken = 0;
      _actions = 0;
      _banner = 'معركة السفن';
    });
    Sfx.instance.play('nv_creak');
    Sfx.instance.loop('nv_ambience');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted || _disposed) return;
    _beginPlayerTurn();
  }

  void _beginPlayerTurn() {
    setState(() {
      _phase = _Phase.playerTurn;
      _banner = 'دورك';
    });
  }

  Future<void> _play(NavalAction a) async {
    final m = _m!;
    final side = m.turn;
    final from = m.posOf(side);
    if (side == Side.player) _actions++;
    final o = m.apply(a);
    if (a.fire) {
      _hit = o.hit;
      _sank = o.sank;
      _from = from;
      _to = a.target;
      _kind = _Anim.fire;
      if (o.hit) {
        if (side == Side.player) {
          _dmgDealt++;
        } else {
          _dmgTaken++;
        }
      }
      Sfx.instance.play('nv_cannon');
    } else {
      final v = _pixelVec(a.target) - _pixelVec(from);
      if (side == Side.player) {
        _playerAngle = atan2(v.dy, v.dx);
      } else {
        _enemyAngle = atan2(v.dy, v.dx);
      }
      _from = from;
      _to = a.target;
      _kind = _Anim.sail;
      Sfx.instance.play('nv_creak');
    }
    setState(() {
      _side = side;
      _phase = _Phase.busy;
      _banner = side == Side.player ? 'دورك' : 'دور القرصان';
    });
    HapticFeedback.selectionClick();
    final ms = a.fire ? (o.sank ? 1500 : 1000) : 550;
    _anim.duration = Duration(milliseconds: ms);
    if (a.fire) {
      Future<void>.delayed(Duration(milliseconds: (ms * 0.55).round()), () {
        if (!mounted || _disposed) return;
        Sfx.instance.play(
          o.hit ? (o.sank ? 'nv_sink' : 'nv_hit') : 'nv_splash',
        );
      });
    }
    await _anim.forward(from: 0);
    if (!mounted || _disposed) return;
    setState(() => _kind = _Anim.none);
    if (m.isOver) {
      await _finish();
    } else if (m.turn == Side.enemy) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted || _disposed) return;
      await _play(aiAction(m, _diff, _rng));
    } else {
      _beginPlayerTurn();
    }
  }

  Future<void> _finish() async {
    final m = _m!;
    setState(() {
      _phase = _Phase.over;
      _banner = m.playerWon ? 'انتصار!' : (m.draw ? 'تعادل' : 'غرقت سفينتك');
    });
    Sfx.instance.stopLoop();
    final won = m.playerWon;
    final coins = navalCoins(_diff, m);
    if (coins > 0) await widget.points.award(coins, 'naval:${_diff.name}');
    ShipSkin? unlocked;
    if (!m.draw) unlocked = await _stats?.record(won);
    if (m.draw) await _stats?.recordDraw();
    if (unlocked != null) {
      await ShopStore.instance.unlockShipSkin(unlocked.id);
    }
    // Pirate week: first win of the day drops a box (award first, animate second).
    ChestReward? box;
    if (won && _stats != null && _stats!.pirateDropAvailable(_now)) {
      await _stats!.markPirateDrop(_now);
      box = await ShopStore.instance.grantChest(
        kChestCatalog.first,
        random: _rng,
      );
    }
    if (!mounted) return;
    Sfx.instance.play(won ? 'box_reveal_premium' : (m.draw ? 'draw' : 'loss'));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() {
      _banner =
          '${won ? (m.flawless ? 'نظيف! ' : '') : ''}'
          'ضربات منك: $_dmgDealt · عليك: $_dmgTaken'
          '${unlocked != null ? ' · فتحت ${unlocked.name}' : ''}';
    });
    await showGameResult(
      context,
      outcome: won
          ? GameOutcome.win
          : (m.draw ? GameOutcome.draw : GameOutcome.loss),
      stars: won ? (m.flawless ? 3 : _diff.index + 1) : 0,
      points: coins,
      theme: ResultTheme.trophy,
      onRematch: () => setState(() => _phase = _Phase.hub),
    );
    if (box != null && widget.dropPirateBox && mounted) {
      await showChestReveal(context, kChestCatalog.first, box);
    }
  }

  // ---------- input ----------

  Offset _pixelVec(Hex h) =>
      Offset(sqrt(3) * (h.q + h.r / 2), 1.5 * h.r.toDouble());

  void _tap(Offset p, NavalBoard b) {
    final m = _m;
    if (m == null || _phase != _Phase.playerTurn || m.turn != Side.player) {
      return;
    }
    final h = b.hexAt(p);
    if (h == null) return;
    if (h == m.playerPos) {
      setState(() => _mode = _Mode.move);
      return;
    }
    if (_mode == _Mode.move && m.moves(Side.player).contains(h)) {
      _play(NavalAction.move(h));
    } else if (_mode == _Mode.fire && m.fireTargets(Side.player).contains(h)) {
      _play(NavalAction.fire(h));
    }
  }

  Future<void> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تنسحب من المعركة؟'),
        content: Text(
          _actions > 0
              ? 'ما راح تحصل على عملات وبتنحسب خسارة على سلسلتك.'
              : 'ما راح تحصل على عملات وما بتتسجّل خسارة.',
        ),
        actions: [
          TextButton(
            key: const Key('nv_stay'),
            onPressed: () => Navigator.pop(c, false),
            child: const Text('كمّل'),
          ),
          TextButton(
            key: const Key('nv_leave'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('انسحب'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      // quitting after the first move is a loss for the streak (no coins),
      // so leaving can't save a streak. Before any move it records nothing.
      if (_actions > 0) await _stats?.record(false);
      if (mounted) Navigator.of(context).pop();
    }
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_inMatch,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _inMatch) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: p.canvas,
        appBar: AppBar(
          backgroundColor: p.canvas,
          title: const Text('معركة السفن'),
        ),
        body: _phase == _Phase.hub ? _hub(p) : _battle(p),
      ),
    );
  }

  Widget _hub(RelayPalette p) {
    final stats = _stats;
    final shop = ShopStore.instance;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Container(
              key: const Key('nv_coins'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE08A),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'الفوز حتى ${NavalConfig.winCoins[_diff]! * (100 + NavalConfig.flawlessBonusPct) ~/ 100} عملة (نظيف +${NavalConfig.flawlessBonusPct}%)',
                style: const TextStyle(
                  color: Color(0xFF5D4300),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final d in NavalDifficulty.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      key: Key('nv_diff_${d.name}'),
                      label: Text(_diffLabels[d]!),
                      selected: _diff == d,
                      onSelected: (_) => setState(() => _diff = d),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'أسطولك',
            style: TextStyle(
              color: p.ink,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final s in kShipSkins)
                _skinTile(p, s, shop.shipSkins.contains(s.id), shop),
            ],
          ),
          const SizedBox(height: 12),
          if (stats != null)
            Text(
              'سلسلة الفوز: ${stats.streak} · الأفضل: ${stats.bestStreak} · انتصارات: ${stats.wins}',
              key: const Key('nv_stats'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          const SizedBox(height: 4),
          Text(
            'تحرّك حتى خليتين أو اطلق مدفعك (مدى 3 على خط مستقيم). الصخور تسدّ الطريق والنار. الرياح تعطيك خطوة زيادة لو مشيت بإتجاهها.',
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          if (PirateWeek.isActive(_now))
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                '🏴‍☠️ كنز القراصنة: أول فوز اليوم بيجيبلك صندوق',
                key: Key('nv_pirate'),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('nv_start'),
            onPressed: _start,
            child: const Text('ابدأ المعركة'),
          ),
        ],
      ),
    );
  }

  Widget _skinTile(RelayPalette p, ShipSkin s, bool owned, ShopStore shop) {
    final selected = shop.shipSkin == s.id;
    return GestureDetector(
      key: Key('nv_skin_${s.id}'),
      onTap: owned ? () => shop.selectShipSkin(s.id) : null,
      child: Container(
        width: 78,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: owned ? 0.9 : 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFFFB300) : p.line,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 44,
              height: 38,
              child: CustomPaint(
                painter: _ShipPainter(
                  sail: Color(s.sail),
                  trim: Color(s.trim),
                  dim: !owned,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              owned ? s.name : 'سلسلة ${s.streak}',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.ink, fontSize: 10),
            ),
            if (!owned) const Icon(Icons.lock_rounded, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _hearts(RelayPalette p, String label, int hearts, Key k) {
    return Column(
      key: k,
      children: [
        Text(label, style: TextStyle(color: p.muted, fontSize: 11)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < NavalConfig.hearts; i++)
              Icon(
                i < hearts
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 20,
                color: const Color(0xFFE2574C),
              ),
          ],
        ),
      ],
    );
  }

  Widget _battle(RelayPalette p) {
    final m = _m!;
    final turnText = m.turn == Side.player ? 'دورك' : 'دور القرصان';
    final fireOn = _mode == _Mode.fire;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _hearts(p, 'أنت', m.playerHearts, const Key('nv_hearts_me')),
              Column(
                children: [
                  Container(
                    key: const Key('nv_turn'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: m.turn == Side.player
                          ? const Color(0xFFB8E6C4)
                          : const Color(0xFFF4B9B2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _phase == _Phase.over || _phase == _Phase.intro
                          ? _banner
                          : turnText,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(
                    'الجولة ${min(m.round, NavalConfig.maxRounds)}/${NavalConfig.maxRounds}',
                    key: const Key('nv_round'),
                    style: TextStyle(
                      color: m.round >= NavalConfig.warnRound
                          ? const Color(0xFFD32F2F)
                          : p.muted,
                      fontSize: 11,
                      fontWeight: m.round >= NavalConfig.warnRound
                          ? FontWeight.w900
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
              _hearts(p, 'القرصان', m.enemyHearts, const Key('nv_hearts_en')),
            ],
          ),
        ),
        if (_tutorial)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'اللي بيبحر بخط خصمه بينضرب أول',
              key: const Key('nv_hint'),
              style: TextStyle(
                color: p.ink,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final b = NavalBoard(Size(c.maxWidth, c.maxHeight));
              return GestureDetector(
                key: const Key('nv_board'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tap(d.localPosition, b),
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => CustomPaint(
                    size: Size(c.maxWidth, c.maxHeight),
                    painter: _SeaPainter(
                      board: b,
                      match: m,
                      t: _anim.value,
                      kind: _kind,
                      side: _side,
                      from: _from,
                      to: _to,
                      hit: _hit,
                      sank: _sank,
                      playerAngle: _playerAngle,
                      enemyAngle: _enemyAngle,
                      skin: _skin,
                      highlight: _phase == _Phase.playerTurn
                          ? (fireOn
                                ? m.fireTargets(Side.player).toSet()
                                : m.moves(Side.player))
                          : const {},
                      fireMode: fireOn,
                      danger: _tutorial && _phase == _Phase.playerTurn
                          ? m.dangerCells(Side.enemy)
                          : const {},
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Row(
            children: [
              Expanded(
                child:
                    (_mode == _Mode.move
                    ? FilledButton.new
                    : OutlinedButton.new)(
                      key: const Key('nv_btn_move'),
                      onPressed: _phase == _Phase.playerTurn
                          ? () => setState(() => _mode = _Mode.move)
                          : null,
                      child: const Text('إبحر'),
                    ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: (fireOn ? FilledButton.new : OutlinedButton.new)(
                  key: const Key('nv_btn_fire'),
                  onPressed: _phase == _Phase.playerTurn
                      ? () => setState(() => _mode = _Mode.fire)
                      : null,
                  child: const Text('مدفع'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------- geometry ----------------

/// Board geometry (shared by the painter and the tap handling).
@visibleForTesting
class NavalBoard {
  NavalBoard(this.size) {
    final w = size.width - 16, h = size.height - 16;
    r = min(
      w / (sqrt(3) * (NavalConfig.cols + 0.5)),
      h / (1.5 * (NavalConfig.rows - 1) + 2),
    );
    final bw = sqrt(3) * r * (NavalConfig.cols + 0.5);
    final bh = r * (1.5 * (NavalConfig.rows - 1) + 2);
    origin = Offset(
      (size.width - bw) / 2 + sqrt(3) * r / 2,
      (size.height - bh) / 2 + r,
    );
  }
  final Size size;
  late final double r;
  late final Offset origin;

  Offset center(Hex h) => Offset(
    origin.dx + sqrt(3) * r * (h.col + 0.5 * (h.row & 1)),
    origin.dy + 1.5 * r * h.row,
  );

  Hex? hexAt(Offset p) {
    Hex? best;
    var bd = r * 0.95;
    for (final h in allCells()) {
      final d = (center(h) - p).distance;
      if (d < bd) {
        bd = d;
        best = h;
      }
    }
    return best;
  }

  Path hexPath(Hex h, [double k = 1]) {
    final c = center(h);
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = pi / 180 * (60 * i - 30);
      final pt = c + Offset(cos(a), sin(a)) * (r * k);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }
}

// ---------------- painters ----------------

class _SeaPainter extends CustomPainter {
  _SeaPainter({
    required this.board,
    required this.match,
    required this.t,
    required this.kind,
    required this.side,
    required this.from,
    required this.to,
    required this.hit,
    required this.sank,
    required this.playerAngle,
    required this.enemyAngle,
    required this.skin,
    required this.highlight,
    required this.fireMode,
    this.danger = const {},
  });

  /// Cells the pirate can shoot now (tutorial markers on the sailing cells).
  final Set<Hex> danger;

  final NavalBoard board;
  final NavalMatch match;
  final double t;
  final _Anim kind;
  final Side side;
  final Hex from;
  final Hex to;
  final bool hit;
  final bool sank;
  final double playerAngle;
  final double enemyAngle;
  final ShipSkin skin;
  final Set<Hex> highlight;
  final bool fireMode;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B5E86), Color(0xFF2A86B3)],
        ).createShader(Offset.zero & size),
    );
    final cellFill = Paint()..color = const Color(0x2AFFFFFF);
    final cellLine = Paint()
      ..color = const Color(0x55FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final h in allCells()) {
      final path = board.hexPath(h, 0.97);
      canvas.drawPath(path, cellFill);
      canvas.drawPath(path, cellLine);
      // little waves
      final c = board.center(h);
      canvas.drawArc(
        Rect.fromCenter(center: c.translate(-4, 6), width: 12, height: 6),
        0,
        pi,
        false,
        Paint()
          ..color = const Color(0x33FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    final hl = Paint()
      ..color = (fireMode ? const Color(0x66E53935) : const Color(0x6600E676));
    for (final h in highlight) {
      canvas.drawPath(board.hexPath(h, 0.94), hl);
    }
    if (!fireMode) {
      final mark = Paint()
        ..color = const Color(0xFFFF5252)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      for (final h in highlight) {
        if (!danger.contains(h)) continue;
        final c = board.center(h);
        final k = board.r * 0.3;
        canvas.drawLine(c.translate(-k, -k), c.translate(k, k), mark);
        canvas.drawLine(c.translate(-k, k), c.translate(k, -k), mark);
      }
    }
    for (final r in match.rocks) {
      _rock(canvas, board.center(r));
    }
    _wind(canvas, size);

    // ships
    _drawSide(canvas, Side.player);
    _drawSide(canvas, Side.enemy);
    _projectile(canvas);
  }

  void _drawSide(Canvas canvas, Side s) {
    final isPlayer = s == Side.player;
    final pos = match.posOf(s);
    var c = board.center(pos);
    if (kind == _Anim.sail && side == s) {
      c = Offset.lerp(
        board.center(from),
        board.center(to),
        Curves.easeInOut.transform(t),
      )!;
    }
    final hearts = isPlayer ? match.playerHearts : match.enemyHearts;
    var scale = 1.0;
    var angle = isPlayer ? playerAngle : enemyAngle;
    var flash = 0.0;
    var alpha = 1.0;
    final targeted = kind == _Anim.fire && hit && side != s;
    if (targeted) {
      // after the ball lands (t>0.55): hit flash, or sinking
      if (t > 0.55) {
        final k = (t - 0.55) / 0.45;
        if (hearts <= 0) {
          scale = 1 - 0.5 * k;
          angle += 0.9 * k;
          alpha = 1 - k;
          c = c.translate(0, k * board.r * 0.5);
        } else {
          flash = (sin(k * pi * 3)).abs();
        }
      }
    } else if (hearts <= 0) {
      return; // already sunk
    }
    if (hearts <= 0 && !targeted) return;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle + pi / 2); // ship art points up
    canvas.scale(scale);
    final sail = isPlayer ? Color(skin.sail) : const Color(0xFF2B2B2B);
    final trim = isPlayer ? Color(skin.trim) : const Color(0xFFB71C1C);
    _ship(canvas, board.r * 0.9, sail, trim, alpha, flash);
    canvas.restore();
    if (targeted && hearts <= 0 && t > 0.55) {
      final k = (t - 0.55) / 0.45;
      for (var i = 0; i < 5; i++) {
        canvas.drawCircle(
          c.translate((i - 2) * 6.0, -k * 26 - i * 3),
          2.5 + i % 2,
          Paint()..color = Colors.white.withValues(alpha: (1 - k) * 0.8),
        );
      }
    }
  }

  void _projectile(Canvas canvas) {
    if (kind != _Anim.fire) return;
    // the shooter did not move, so "from" is its cell
    final src = board.center(from);
    final dst = board.center(to);
    if (t < 0.55) {
      final k = t / 0.55;
      final p = Offset.lerp(src, dst, k)!;
      final arc = -sin(k * pi) * board.r * 0.7;
      canvas.drawCircle(
        p.translate(0, arc),
        board.r * 0.16,
        Paint()..color = Colors.black87,
      );
      // muzzle smoke
      canvas.drawCircle(
        src,
        board.r * (0.3 + 0.5 * k),
        Paint()..color = Colors.white.withValues(alpha: 0.5 * (1 - k)),
      );
    } else {
      final k = (t - 0.55) / 0.45;
      if (hit) {
        canvas.drawCircle(
          dst,
          board.r * (0.3 + 0.7 * k),
          Paint()
            ..color = const Color(0xFFFF8F00).withValues(alpha: 0.8 * (1 - k)),
        );
      } else {
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            dst,
            board.r * (0.25 + 0.3 * i) * (0.4 + k),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.7 * (1 - k))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      }
    }
  }

  void _rock(Canvas canvas, Offset c) {
    final r = board.r * 0.55;
    final path = Path()
      ..moveTo(c.dx - r, c.dy + r * 0.5)
      ..lineTo(c.dx - r * 0.6, c.dy - r * 0.5)
      ..lineTo(c.dx - r * 0.1, c.dy - r * 0.8)
      ..lineTo(c.dx + r * 0.6, c.dy - r * 0.3)
      ..lineTo(c.dx + r, c.dy + r * 0.5)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF6D6A66));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF3E3C3A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _wind(Canvas canvas, Size size) {
    final c = Offset(size.width - 34, 34);
    canvas.drawCircle(c, 26, Paint()..color = const Color(0x55000000));
    final d = kHexDirs[match.windDir % 6];
    final v = Offset(sqrt(3) * (d.q + d.r / 2), 1.5 * d.r.toDouble());
    final u = v / v.distance;
    final tip = c + u * 18, tail = c - u * 18;
    final paint = Paint()
      ..color = const Color(0xFFFFF59D)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tail, tip, paint);
    final ang = atan2(u.dy, u.dx);
    for (final da in [2.6, -2.6]) {
      canvas.drawLine(
        tip,
        tip + Offset(cos(ang + da), sin(ang + da)) * 10,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SeaPainter old) => true;
}

/// Ship art, pointing up, centred at the origin. Placeholder vector art until
/// the designer's sprites are integrated.
void _ship(
  Canvas canvas,
  double s,
  Color sail,
  Color trim,
  double alpha,
  double flash,
) {
  Color tint(Color c) =>
      Color.lerp(c, const Color(0xFFFF1744), flash)!.withValues(alpha: alpha);
  final hull = Path()
    ..moveTo(0, -s)
    ..quadraticBezierTo(s * 0.65, -s * 0.2, s * 0.45, s * 0.8)
    ..lineTo(-s * 0.45, s * 0.8)
    ..quadraticBezierTo(-s * 0.65, -s * 0.2, 0, -s)
    ..close();
  canvas.drawPath(hull, Paint()..color = tint(trim));
  canvas.drawPath(
    hull,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.45 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
  );
  final sailPath = Path()
    ..moveTo(0, -s * 0.7)
    ..lineTo(s * 0.5, s * 0.2)
    ..lineTo(-s * 0.5, s * 0.2)
    ..close();
  canvas.drawPath(sailPath, Paint()..color = tint(sail));
  canvas.drawLine(
    Offset(0, -s * 0.75),
    Offset(0, s * 0.45),
    Paint()
      ..color = Colors.black54.withValues(alpha: alpha)
      ..strokeWidth = 2,
  );
}

class _ShipPainter extends CustomPainter {
  _ShipPainter({required this.sail, required this.trim, this.dim = false});
  final Color sail;
  final Color trim;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    _ship(canvas, size.height * 0.48, sail, trim, dim ? 0.4 : 1, 0);
  }

  @override
  bool shouldRepaint(covariant _ShipPainter old) =>
      old.sail != sail || old.trim != trim || old.dim != dim;
}
