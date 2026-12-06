import 'package:flutter/material.dart';

import '../../services/game_points.dart';
import '../../services/sfx.dart';
import 'widgets/game_result_dialog.dart';
import '../../services/games/memory_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Memory matching game (shop unlock). Solo, local, instant.
class MemoryPage extends StatefulWidget {
  const MemoryPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  MemoryGame _g = MemoryGame();
  int? _peek;
  bool _busy = false;
  bool _awarded = false;

  void _newRound() {
    setState(() {
      _g = MemoryGame();
      _peek = null;
      _busy = false;
      _awarded = false;
    });
  }

  Future<void> _tap(int i) async {
    if (_busy || _g.won) return;
    final r = _g.flip(i);
    if (r == 'ignore') return;
    setState(() {});
    Sfx.instance.play(switch (r) {
      'match' => 'mem_match',
      'miss' => 'mem_mismatch',
      _ => 'mem_flip',
    });
    if (r == 'miss') {
      _busy = true;
      _peek = i;
      setState(() {});
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      setState(() {
        _peek = null;
        _busy = false;
      });
    }
    if (_g.won && !_awarded) {
      _awarded = true;
      await widget.points.award(kMemoryWinPoints, 'memory');
      setState(() {});
      final stars = _g.moves <= 12 ? 3 : (_g.moves <= 20 ? 2 : 1);
      Sfx.instance.play('win');
      Future<void>.delayed(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        showGameResult(
          context,
          outcome: GameOutcome.win,
          stars: stars,
          points: kMemoryWinPoints,
          theme: ResultTheme.fox,
          onRematch: _newRound,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('لعبة الذاكرة'),
        actions: [
          IconButton(
            key: const Key('memory_new'),
            tooltip: 'جولة جديدة',
            onPressed: _newRound,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SurfaceCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _g.won ? 'ربحت! +$kMemoryWinPoints نقطة' : 'طابق الأزواج',
                  key: const Key('memory_status'),
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                ),
                Text(
                  'الحركات: ${_g.moves}',
                  key: const Key('memory_moves'),
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            key: const Key('memory_grid'),
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (var i = 0; i < kMemoryCells; i++)
                SurfaceCard(
                  key: Key('memory_cell_$i'),
                  padding: EdgeInsets.zero,
                  margin: EdgeInsets.zero,
                  borderColor:
                      _g.revealed[i] ? p.emerald : null,
                  onTap: () => _tap(i),
                  child: Center(
                    child: Text(
                      _g.faceUp(i, _peek) ? _g.cards[i] : '؟',
                      style: TextStyle(
                        fontSize: 26,
                        color: _g.faceUp(i, _peek) ? null : p.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
