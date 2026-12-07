import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/game_coins.dart';
import '../../services/games/treasure_logic.dart';
import '../../services/sfx.dart';
import '../../services/shop.dart';
import '../../theme/app_theme.dart';
import '../../widgets/fanak_mascot.dart';
import '../shop_page.dart';

/// "جزيرة الكنز": 6x6 face-down tiles, 3 digs a day, a new map each midnight.
/// Award first (coins / chest are granted and saved), animate second.
class TreasurePage extends StatefulWidget {
  const TreasurePage({
    super.key,
    this.random,
    this.clock,
    this.showChestAnimation = true,
  });

  final Random? random;
  final DateTime Function()? clock;

  /// Test seam: skip the box animation after a chest tile.
  final bool showChestAnimation;

  @override
  State<TreasurePage> createState() => _TreasurePageState();
}

class _TreasurePageState extends State<TreasurePage>
    with WidgetsBindingObserver {
  TreasureState? _s;
  bool _busy = false;
  String _note = '';
  DigResult? _last;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = _s;
    if (state == AppLifecycleState.resumed && s != null && s.isStale(_now())) {
      _reload();
    }
  }

  Future<void> _reload() async {
    final s = await TreasureState.load(_now());
    if (!mounted) return;
    setState(() {
      _s = s;
      _note = '';
      _last = null;
    });
    // crash recovery: pay any dig that was saved but never paid
    for (final d in s.ungranted) {
      await _pay(s, d);
    }
    if (mounted) setState(() {});
  }

  /// Pay a dig's reward exactly once (marks it granted). Returns the chest
  /// reward when the tile was the chest.
  Future<ChestReward?> _pay(TreasureState s, DigResult res) async {
    ChestReward? box;
    if (res.coins > 0) await GameCoins.shared.grant(res.coins);
    if (res.stolen > 0) {
      // spend() refuses when the balance is short, so take only what's there
      final take = min(res.stolen, GameCoins.shared.balance);
      if (take > 0) await GameCoins.shared.spend(take);
    }
    if (res.tile == TreasureTile.chest) {
      box = await ShopStore.instance.grantChest(
        kChestCatalog.first,
        random: widget.random,
      );
    }
    await s.markGranted(res);
    return box;
  }

  Future<void> _dig(int i) async {
    var s = _s;
    if (s == null || _busy) return;
    if (s.isStale(_now())) {
      // midnight passed: show the new map and let the player choose again
      await _reload();
      return;
    }
    if (s.exhausted || s.isDug(i)) return;
    _busy = true;
    try {
      HapticFeedback.lightImpact();
      Sfx.instance.play('tr_dig');
      final res = await s.dig(i, random: widget.random);
      if (res == null) return;
      // 1) award first (saved), 2) animate second
      final box = await _pay(s, res);
      if (!mounted) return;
      setState(() {
        _last = res;
        _note = switch (res.tile) {
          TreasureTile.sand => 'رمل فقط... جرّب مكان ثاني',
          TreasureTile.pouch => '+${res.coins} عملة! كيس نقود',
          TreasureTile.gem => '+${res.coins} عملة! جوهرة',
          TreasureTile.crab =>
            res.stolen > 0
                ? 'سرطان! سرق ${res.stolen} عملات'
                : 'سرطان! بس ما عندك شي يسرقه',
          TreasureTile.chest => 'وجدت صندوق كنز!',
        };
      });
      // the chest tile stays quiet: the box sequence plays its own sounds
      final key = switch (res.tile) {
        TreasureTile.sand => 'tr_dig',
        TreasureTile.pouch || TreasureTile.gem => 'tr_jingle',
        TreasureTile.crab => 'tr_squeak',
        TreasureTile.chest => null,
      };
      if (key != null) Sfx.instance.play(key);
      if (box != null && widget.showChestAnimation) {
        _busy = false;
        await showChestReveal(context, kChestCatalog.first, box);
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _s;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('جزيرة الكنز'),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _topBar(p, s),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    _note.isEmpty
                        ? (s.exhausted ? '' : 'اضغط على بلاطة لتحفر')
                        : _note,
                    key: const Key('tr_note'),
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Stack(
                      children: [
                        Positioned.fill(child: _grid(p, s)),
                        if (s.exhausted) _hammock(p),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _topBar(RelayPalette p, TreasureState s) {
    Widget chip(Key k, IconData ic, String t) => Container(
      key: k,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE08A),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ic, size: 18, color: const Color(0xFF5D4300)),
          const SizedBox(width: 6),
          Text(
            t,
            style: const TextStyle(
              color: Color(0xFF5D4300),
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          chip(
            const Key('tr_digs'),
            Icons.construction_rounded,
            'الحفر المتبقي: ${s.digsLeft}',
          ),
          chip(
            const Key('tr_haul'),
            Icons.monetization_on_rounded,
            'غنيمة اليوم: ${s.haul}',
          ),
        ],
      ),
    );
  }

  Widget _grid(RelayPalette p, TreasureState s) {
    return LayoutBuilder(
      builder: (context, c) {
        final side = min(c.maxWidth, c.maxHeight);
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: TreasureConfig.side,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemCount: TreasureConfig.tiles,
              itemBuilder: (_, i) => _tile(p, s, i),
            ),
          ),
        );
      },
    );
  }

  Widget _tile(RelayPalette p, TreasureState s, int i) {
    final r = s.resultAt(i);
    final open = r != null;
    final (IconData, Color) face = open
        ? switch (r.tile) {
            TreasureTile.sand => (Icons.grain_rounded, const Color(0xFFC9A66B)),
            TreasureTile.pouch => (
              Icons.savings_rounded,
              const Color(0xFFB8860B),
            ),
            TreasureTile.gem => (
              Icons.diamond_rounded,
              const Color(0xFF29A8D6),
            ),
            TreasureTile.crab => (
              Icons.bug_report_rounded,
              const Color(0xFFD9483B),
            ),
            TreasureTile.chest => (
              Icons.inventory_2_rounded,
              const Color(0xFF8A5A2B),
            ),
          }
        : (Icons.help_outline_rounded, const Color(0xFF7A5C2E));
    return GestureDetector(
      key: Key('tr_tile_$i'),
      onTap: open || s.exhausted ? null : () => _dig(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        decoration: BoxDecoration(
          color: open ? const Color(0xFFF3E3BD) : const Color(0xFFD2A765),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: r != null && identical(r, _last)
                ? const Color(0xFFFFB300)
                : const Color(0x33000000),
            width: r != null && identical(r, _last) ? 2.5 : 1,
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
          child: Icon(face.$1, key: ValueKey(open), color: face.$2, size: 24),
        ),
      ),
    );
  }

  Widget _hammock(RelayPalette p) {
    return Positioned.fill(
      child: Container(
        key: const Key('tr_exhausted'),
        decoration: BoxDecoration(
          color: p.canvas.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 220,
              height: 150,
              child: CustomPaint(
                painter: _HammockPainter(),
                child: const Align(
                  alignment: Alignment(0, -0.25),
                  child: FanakMascot(size: 70, mood: FanakMood.sleepy),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'ارجع بكرة',
              style: TextStyle(
                color: p.ink,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final d in _s?.dug ?? const <DigResult>[])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      children: [
                        Icon(switch (d.tile) {
                          TreasureTile.sand => Icons.grain_rounded,
                          TreasureTile.pouch => Icons.savings_rounded,
                          TreasureTile.gem => Icons.diamond_rounded,
                          TreasureTile.crab => Icons.bug_report_rounded,
                          TreasureTile.chest => Icons.inventory_2_rounded,
                        }, color: p.ink),
                        Text(
                          d.net == 0
                              ? '-'
                              : (d.net > 0 ? '+${d.net}' : '${d.net}'),
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'غنيمة اليوم: ${_s?.haul ?? 0} · أفضل غنيمة: ${_s?.bestHaul ?? 0}',
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _HammockPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final trunk = Paint()
      ..color = const Color(0xFF7A5230)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(8, size.height * 0.15),
      Offset(8, size.height),
      trunk,
    );
    canvas.drawLine(
      Offset(size.width - 8, size.height * 0.15),
      Offset(size.width - 8, size.height),
      trunk,
    );
    final cloth = Path()
      ..moveTo(8, size.height * 0.28)
      ..quadraticBezierTo(
        size.width / 2,
        size.height * 0.95,
        size.width - 8,
        size.height * 0.28,
      );
    canvas.drawPath(
      cloth,
      Paint()
        ..color = const Color(0xFFE2574C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
