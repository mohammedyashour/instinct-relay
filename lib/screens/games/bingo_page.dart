import 'dart:async';

import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../widgets/fanak_mascot.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/bingo_logic.dart';
import '../../services/games/games_voice.dart';

/// Bingo Blitz-style caller bingo: the mascot calls drawn numbers out loud
/// (offline voice when the native build supports it), the user taps to daub,
/// AI seats auto-daub. First completed line wins. Fully local and instant.
class BingoPage extends StatefulWidget {
  const BingoPage({super.key, required this.points, this.voice});

  final GamePoints points;

  /// Caller voice; injectable in tests. Defaults to the native voice chain.
  final GamesVoice? voice;

  @override
  State<BingoPage> createState() => _BingoPageState();
}

/// Letter colors, Blitz style.
const _letterColors = {
  'B': Color(0xFFE84A6F),
  'I': Color(0xFFFF9F45),
  'N': Color(0xFFF7C948),
  'G': Color(0xFF4CAF50),
  'O': Color(0xFF7B61FF),
};

class _BingoPageState extends State<BingoPage> {
  static const _paceKey = 'bingo_call_pace_ms';
  static const _paces = {'بطيء': 4500, 'عادي': 3500, 'سريع': 2200};

  int _aiCount = 1;
  int _cardCount = 1;
  int _paceMs = 3500;
  BingoGame? _game;
  Timer? _caller;
  String _status = '';
  bool _awarded = false;
  late final GamesVoice _voice = widget.voice ?? GamesVoice();

  static const _aiNames = ['فنك ١', 'فنك ٢', 'فنك ٣'];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final v = p.getInt(_paceKey);
      if (v != null && mounted && _paces.values.contains(v)) {
        setState(() => _paceMs = v);
      }
    });
  }

  Future<void> _setPace(int ms) async {
    setState(() => _paceMs = ms);
    final p = await SharedPreferences.getInstance();
    await p.setInt(_paceKey, ms);
    if (_game != null) _drawLoop(); // apply live
  }

  @override
  void dispose() {
    _caller?.cancel();
    super.dispose();
  }

  void _start() {
    _caller?.cancel();
    final g = BingoGame.start(
      _aiCount,
      _aiNames.take(_aiCount).toList(),
      userCards: _cardCount,
    );
    setState(() {
      _game = g;
      _status = 'فينكس ينادي…';
      _awarded = false;
    });
    _drawLoop();
  }

  void _drawLoop() {
    _caller?.cancel();
    _caller = Timer.periodic(Duration(milliseconds: _paceMs), (_) => _draw());
    _draw(); // first call right away
  }

  Future<void> _draw() async {
    final g = _game;
    if (g == null || !mounted) return;
    final n = g.drawNext();
    if (n == null) {
      _caller?.cancel();
      if (g.winner == null) {
        setState(() => _status = 'خلصت الأرقام بدون بينغو. تعادل!');
      }
      return;
    }
    setState(() {});
    await _voice.say('${bingoLetter(n)} $n');
    if (g.winner != null) {
      _caller?.cancel();
      await _finish(won: false, who: g.winner!.name);
    }
  }

  Future<void> _finish({required bool won, String? who}) async {
    if (_awarded) return;
    _awarded = true;
    _caller?.cancel();
    if (won) {
      final pts = kBingoWinPoints(_aiCount);
      await widget.points.award(pts, 'bingo:$_aiCount');
      setState(() => _status = 'بينغو! ربحت +$pts عملة');
      _showResult(GameOutcome.win, _aiCount.clamp(1, 3), pts);
    } else {
      setState(() => _status = 'بينغو لـ $who! جرّب مرة ثانية');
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
        onRematch: _start,
      );
    });
  }

  void _daub(int cardIndex, int n) {
    final g = _game;
    if (g == null || g.winner != null) return;
    if (g.userDaub(cardIndex, n)) {
      Sfx.instance.play('bingo_daub');
      setState(() {});
    }
  }

  Future<void> _claim() async {
    final g = _game;
    if (g == null) return;
    if (g.claimBingo()) {
      await _finish(won: true);
    }
  }

  void _quit() {
    _caller?.cancel();
    setState(() => _game = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('بينغو', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_game != null)
            IconButton(
              key: const Key('bingo_quit'),
              icon: const Icon(Icons.close_rounded),
              tooltip: 'إنهاء الجولة',
              onPressed: _quit,
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4AA3DF), Color(0xFF9FD8F6), Color(0xFFDFF3FF)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [const _Clouds(), _game == null ? _setup() : _play()],
          ),
        ),
      ),
    );
  }

  Widget _setup() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        const Center(child: _PhoenixCaller(size: 64)),
        const SizedBox(height: 6),
        const Text(
          'فينكس ينادي الأرقام بصوته، وأنت اشطب على بطاقتك!\nخصوم محليون سريعون · أوفلاين',
          key: Key('bingo_honesty'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 16),
        const Text(
          'عدد الخصوم:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 1; n <= 3; n++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  key: Key('bingo_count_$n'),
                  label: Text('$n'),
                  selected: _aiCount == n,
                  onSelected: (_) => setState(() => _aiCount = n),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'سرعة النداء:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final e in _paces.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  key: Key('bingo_pace_${e.value}'),
                  label: Text(e.key),
                  selected: _paceMs == e.value,
                  onSelected: (_) => _setPace(e.value),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'عدد بطاقاتك:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 1; n <= 4; n++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  key: Key('bingo_cards_$n'),
                  label: Text('$n'),
                  selected: _cardCount == n,
                  onSelected: (_) => setState(() => _cardCount = n),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            key: const Key('bingo_start'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4CAF50),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            ),
            onPressed: _start,
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text('ابدأ!', style: TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'الفوز: ${kBingoWinPoints(_aiCount)} عملة · رصيدك: ${GameCoins.shared.balance}',
            key: const Key('bingo_setup_balance'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _play() {
    final g = _game!;
    final called = g.calledSet;
    final recent = g.calls.length <= 6
        ? g.calls
        : g.calls.sublist(g.calls.length - 6);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        // caller row: mascot + current ball + recent balls
        Row(
          children: [
            const _PhoenixCaller(size: 44),
            const SizedBox(width: 6),
            if (g.currentCall != null) _Ball(g.currentCall!, big: true),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  children: [
                    for (final n in recent.reversed.skip(1))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _Ball(n),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            _status,
            key: const Key('bingo_status'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // user cards (1-4, Blitz-style grid)
        Directionality(
          textDirection: TextDirection.ltr,
          child: _cardCount == 1
              ? _bingoCard(g.players[0].cards[0], 0, g, called)
              : GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: _cardCount == 2 ? 0.72 : 0.62,
                  children: [
                    for (var ci = 0; ci < g.players[0].cards.length; ci++)
                      _bingoCard(g.players[0].cards[ci], ci, g, called),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        Center(
          child: FilledButton.icon(
            key: const Key('bingo_claim'),
            style: FilledButton.styleFrom(
              backgroundColor: g.userHasLine
                  ? const Color(0xFF2196F3)
                  : const Color(0xFF90CAF9),
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: g.userHasLine ? _claim : null,
            icon: const Icon(Icons.campaign_rounded),
            label: const Text(
              'BINGO!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // AI seats
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i < g.players.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Chip(
                  key: Key('bingo_seat_$i'),
                  backgroundColor: Colors.white.withValues(alpha: 0.85),
                  label: Text(
                    g.players[i].name,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
        if (g.winner != null) ...[
          const SizedBox(height: 10),
          Center(
            child: FilledButton.icon(
              key: const Key('bingo_again'),
              onPressed: _start,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('جولة جديدة'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _bingoCard(
    BingoCard card,
    int cardIndex,
    BingoGame g,
    Set<int> called,
  ) {
    return Container(
      key: Key('bingo_card_$cardIndex'),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6C9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFD94A), width: 3),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final l in ['B', 'I', 'N', 'G', 'O'])
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: _letterColors[l],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      l,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var r = 0; r < 5; r++)
            Row(
              children: [
                for (var c = 0; c < 5; c++)
                  Expanded(
                    child: _Cell(
                      key: Key('bingo_cell_${cardIndex}_${r}_$c'),
                      n: card.cells[r][c],
                      free: r == 2 && c == 2,
                      daubed: card.struck[r][c],
                      justCalled: g.currentCall == card.cells[r][c],
                      canDaub:
                          !card.struck[r][c] &&
                          called.contains(card.cells[r][c]),
                      small: _cardCount > 1,
                      onTap: () => _daub(cardIndex, card.cells[r][c]),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Phoenix, the caller. Emoji glyph with a fire fallback when the bird-fire
/// emoji is unsupported on the device font.
class _PhoenixCaller extends StatelessWidget {
  const _PhoenixCaller({this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FanakMascot(size: size),
        const Text(
          'فينكس المتصل',
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            shadows: [Shadow(color: Colors.black26, blurRadius: 3)],
          ),
        ),
      ],
    );
  }
}

class _Ball extends StatelessWidget {
  const _Ball(this.n, {this.big = false});
  final int n;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final color = _letterColors[bingoLetter(n)]!;
    final size = big ? 52.0 : 32.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.9,
          colors: [Colors.white.withValues(alpha: 0.9), color, color],
          stops: const [0.0, 0.45, 1.0],
        ),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Center(
        child: Text(
          '$n',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: big ? 20 : 13,
            shadows: const [Shadow(color: Colors.black38, blurRadius: 2)],
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.n,
    required this.free,
    required this.daubed,
    required this.justCalled,
    required this.canDaub,
    required this.onTap,
    this.small = false,
  });

  final int n;
  final bool free;
  final bool daubed;
  final bool justCalled;
  final bool canDaub;
  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: canDaub ? onTap : null,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: justCalled && !daubed
                ? const Color(0xFFFFF1A8)
                : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: canDaub ? const Color(0xFFFF9F45) : Colors.black12,
              width: canDaub ? 2 : 1,
            ),
          ),
          child: Center(
            child: daubed
                ? Icon(
                    Icons.star_rounded,
                    color: const Color(0xFFE53935),
                    size: small ? 18 : 26,
                  )
                : free
                ? const Icon(
                    Icons.star_border_rounded,
                    color: Color(0xFFE53935),
                    size: 22,
                  )
                : Text(
                    '$n',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF3A3A3A),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Clouds extends StatelessWidget {
  const _Clouds();

  @override
  Widget build(BuildContext context) {
    Widget cloud(double top, double left, double w, double opacity) =>
        Positioned(
          top: top,
          left: left,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: w,
              height: w * 0.35,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(w * 0.2),
              ),
            ),
          ),
        );
    return Stack(
      children: [
        cloud(30, -40, 180, 0.7),
        cloud(90, 220, 220, 0.5),
        cloud(180, -60, 240, 0.4),
        cloud(300, 250, 170, 0.35),
      ],
    );
  }
}
