import 'package:flutter/material.dart';

import '../../services/agent_model_pick.dart';
import '../../services/game_points.dart';
import '../../services/games/bingo_logic.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/move_parse.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Bingo (5x5) against 1-3 AI players, all on-device. One shared model can
/// play every AI seat (fast, one engine load) or each seat uses a different
/// installed model (the engine reloads between turns - slow, shown honestly).
class BingoPage extends StatefulWidget {
  const BingoPage({
    super.key,
    required this.points,
    required this.makeBrain,
    this.installed = const [],
  });

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  /// Installed on-device models, for the per-seat choices.
  final List<InstalledLlm> installed;

  @override
  State<BingoPage> createState() => _BingoPageState();
}

class _BingoPageState extends State<BingoPage> {
  // setup
  int _aiCount = 1;
  bool _perModel = false;
  final List<String?> _seatModels = [null, null, null];

  // game
  BingoGame? _game;
  bool _busy = false;
  String _status = '';
  String _note = '';
  String? _engineError;
  bool _awarded = false;
  GameBrain? _active;
  String? _loadedKey; // last modelKey we asked for (for the loading state)

  static const _aiNames = ['فنك ١', 'فنك ٢', 'فنك ٣'];

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  String _labelOf(String? key) {
    if (key == null) return 'الموديل الافتراضي';
    for (final m in widget.installed) {
      if (m.key == key) return m.label;
    }
    return key;
  }

  String? _seatKey(int seat) => _perModel ? _seatModels[seat] : _seatModels[0];

  void _start() {
    final g = BingoGame.start(_aiCount, _aiNames.take(_aiCount).toList());
    for (var i = 0; i < _aiCount; i++) {
      g.players[i + 1] = BingoPlayer(
        _aiNames[i],
        g.players[i + 1].card,
        modelKey: _seatKey(i),
      );
    }
    setState(() {
      _game = g;
      _busy = false;
      _status = 'دورك: نادِ رقماً';
      _note = '';
      _engineError = null;
      _awarded = false;
      _loadedKey = null;
    });
  }

  void _quit() {
    _active?.cancel();
    setState(() {
      _game = null;
      _engineError = null;
      _busy = false;
    });
  }

  Future<void> _userCall(int n) async {
    final g = _game;
    if (g == null || _busy || g.winner != null || g.current.isUser != true) {
      return;
    }
    setState(() {
      g.call(n);
      _note = '';
    });
    await _afterCall();
  }

  Future<void> _afterCall() async {
    final g = _game!;
    await _checkEnd();
    if (g.winner == null) await _aiTurns();
  }

  Future<void> _checkEnd() async {
    final g = _game!;
    final w = g.winner;
    if (w == null || _awarded) return;
    _awarded = true;
    if (w.isUser) {
      final pts = kBingoWinPoints(_aiCount);
      await widget.points.award(pts, 'bingo:$_aiCount');
      setState(() => _status = 'بينغو! ربحت +$pts نقطة');
    } else {
      setState(() => _status = 'بينغو لـ ${w.name}. جرّب مرة ثانية');
    }
  }

  /// AI seats play in order, strictly sequential (the engine runs one
  /// generation at a time). Never two calls in parallel.
  Future<void> _aiTurns() async {
    final g = _game!;
    setState(() => _busy = true);
    try {
      while (mounted && g.winner == null && !g.current.isUser) {
        final player = g.current;
        final key = player.modelKey;
        if (key != _loadedKey) {
          setState(() => _status = 'يُحمّل موديل ${_labelOf(key)}…');
          _loadedKey = key;
          // The native side reloads on model change; give the state a beat.
          await Future<void>.delayed(const Duration(milliseconds: 150));
          if (!mounted) return;
        }
        setState(() => _status = 'دور ${player.name} — يفكّر…');
        final pick = await _modelPick(player);
        if (!mounted || _engineError != null) return;
        setState(() => g.call(pick));
        await _checkEnd();
      }
      if (mounted && g.winner == null) {
        setState(() => _status = 'دورك: نادِ رقماً');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Two tries at most; a parse failure falls back to the heuristic call
  /// (announced). An engine failure is shown as an error, never silently
  /// swapped to another model.
  Future<int> _modelPick(BingoPlayer player) async {
    final g = _game!;
    const system =
        'You are playing Bingo. It is your turn to call a number. Reply with '
        'EXACTLY one tag: <<pick n>> where n is one of the remaining numbers. '
        'No other words.';
    final prompt =
        'Your card ([n] means already struck):\n${g.cardForPrompt(player)}\n'
        'Remaining numbers: ${g.remaining.join(', ')}\nYour call.';
    final brain = widget.makeBrain(modelKey: player.modelKey, temp: 0.4);
    _active = brain;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        system,
        attempt == 0
            ? prompt
            : '$prompt\nYour last reply was unreadable. Reply with ONLY <<pick n>>.',
      );
      if (!r.ok) {
        if (attempt == 1) {
          setState(() {
            _engineError = r.error ?? 'تعذّر تشغيل النموذج';
            _status = 'توقفت الجولة';
          });
          return 0;
        }
        continue;
      }
      final n = parseBingoPick(r.text!, kBingoMax);
      if (n != null && g.remaining.contains(n)) return n;
    }
    _note = '${player.name} ما قدر ينادي، ناديت عنه بأفضل رقم';
    return g.heuristicCall(player);
  }

  Future<void> _retryEngine() async {
    setState(() => _engineError = null);
    await _aiTurns();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('بينغو'),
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
      body: _game == null ? _setup(p) : _play(p),
    );
  }

  Widget _setup(RelayPalette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text(
          'أنت ضد 1-3 لاعبين من موديلات جهازك · أوفلاين',
          style: TextStyle(color: p.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        Text('عدد لاعبي الذكاء:', style: TextStyle(color: p.ink, fontSize: 14)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var n = 1; n <= 3; n++) ...[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    key: Key('bingo_count_$n'),
                    label: Text('$n'),
                    selected: _aiCount == n,
                    onSelected: (_) => setState(() => _aiCount = n),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        if (_aiCount > 1) ...[
          Text(
            'من يلعب المقاعد؟',
            style: TextStyle(color: p.ink, fontSize: 14),
          ),
          const SizedBox(height: 6),
          RadioListTile<bool>(
            key: const Key('bingo_mode_shared'),
            value: false,
            groupValue: _perModel,
            onChanged: (_) => setState(() => _perModel = false),
            title: const Text('نفس الموديل للكل'),
            subtitle: const Text('أسرع: تحميل واحد'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          RadioListTile<bool>(
            key: const Key('bingo_mode_per'),
            value: true,
            groupValue: _perModel,
            onChanged: (_) => setState(() => _perModel = true),
            title: const Text('موديل مختلف لكل لاعب'),
            subtitle: const Text('كل تبديل موديل بياخد ثواني وبسخّن الجهاز'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ],
        const SizedBox(height: 6),
        for (var s = 0; s < (_perModel ? _aiCount : 1); s++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _perModel ? '${_aiNames[s]}:' : 'الموديل:',
                    style: TextStyle(color: p.ink, fontSize: 13.5),
                  ),
                ),
                DropdownButton<String?>(
                  key: Key('bingo_model_$s'),
                  value: (_perModel ? _seatModels[s] : _seatModels[0]),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('الموديل الافتراضي'),
                    ),
                    for (final m in widget.installed)
                      DropdownMenuItem<String?>(
                        value: m.key,
                        child: Text(m.label),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    if (_perModel) {
                      _seatModels[s] = v;
                    } else {
                      _seatModels[0] = v;
                    }
                  }),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Center(
          child: FilledButton.icon(
            key: const Key('bingo_start'),
            onPressed: _start,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('ابدأ الجولة'),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'الفوز: ${kBingoWinPoints(_aiCount)} نقطة · رصيدك: ${widget.points.total}',
            key: const Key('bingo_setup_balance'),
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _play(RelayPalette p) {
    final g = _game!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Row(
          children: [
            for (final pl in g.players)
              Expanded(
                child: SurfaceCard(
                  key: Key('bingo_seat_${g.players.indexOf(pl)}'),
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  borderColor: pl == g.winner
                      ? p.emerald
                      : (pl == g.current && g.winner == null ? p.amber : null),
                  child: Column(
                    children: [
                      Text(
                        pl.name,
                        style: TextStyle(color: p.ink, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'BINGO',
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 11,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${pl.lines}/5 خطوط',
                        style: TextStyle(color: p.muted, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            _status,
            key: const Key('bingo_status'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink, fontSize: 13.5),
          ),
        ),
        if (_busy && _engineError == null)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        if (_note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Center(
              child: Text(
                _note,
                key: const Key('bingo_note'),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.amber, fontSize: 12),
              ),
            ),
          ),
        if (_engineError != null)
          SurfaceCard(
            key: const Key('bingo_engine_error'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            borderColor: p.danger,
            child: Column(
              children: [
                Text(
                  _engineError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton(
                      key: const Key('bingo_retry_engine'),
                      onPressed: _retryEngine,
                      child: const Text('حاول مرة أخرى'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('bingo_abort'),
                      onPressed: _quit,
                      child: const Text('إنهاء الجولة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text('بطاقتك:', style: TextStyle(color: p.ink, fontSize: 13.5)),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: kBingoSize,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1.4,
          children: [
            for (var i = 0; i < kBingoMax; i++)
              Container(
                key: Key('bingo_cell_$i'),
                decoration: BoxDecoration(
                  color: g.players[0].card.struck[i]
                      ? p.emerald.withValues(alpha: 0.25)
                      : p.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.line),
                ),
                child: Center(
                  child: Text(
                    '${g.players[0].card.cells[i]}',
                    style: TextStyle(
                      color: g.players[0].card.struck[i] ? p.emerald : p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      decoration: g.players[0].card.struck[i]
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (g.winner == null && g.current.isUser && !_busy) ...[
          Text(
            'نادِ رقماً (الكل يشطبه):',
            style: TextStyle(color: p.ink, fontSize: 13.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in g.remaining)
                ActionChip(
                  key: Key('bingo_call_$n'),
                  label: Text('$n'),
                  onPressed: () => _userCall(n),
                ),
            ],
          ),
        ],
        if (g.winner != null) ...[
          Center(
            child: FilledButton.icon(
              key: const Key('bingo_again'),
              onPressed: _start,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('جولة جديدة'),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Center(
          child: Text(
            'رصيدك: ${widget.points.total} نقطة',
            key: const Key('bingo_balance'),
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
