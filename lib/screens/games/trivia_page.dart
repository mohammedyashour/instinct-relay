import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../services/games/word_banks.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Trivia: the model writes a 4-option question; the local bank is the
/// announced fallback. 5 questions per round, points per correct answer.
class TriviaPage extends StatefulWidget {
  const TriviaPage({super.key, required this.points, required this.makeBrain});

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<TriviaPage> createState() => _TriviaPageState();
}

class _TriviaPageState extends State<TriviaPage> {
  static const _roundLen = 5;
  int _qIndex = 0;
  int _correct = 0;
  TriviaItem? _item;
  bool _loading = false;
  int? _picked;
  String _note = '';
  bool _fallbackUsed = false;
  GameBrain? _active;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  bool get _roundOver => _qIndex >= _roundLen;

  Future<void> _next() async {
    _active?.cancel();
    setState(() {
      _loading = true;
      _picked = null;
      _note = '';
      _fallbackUsed = false;
    });
    final brain = widget.makeBrain(temp: 0.7);
    _active = brain;
    TriviaItem? item;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        'You write one Arabic general-knowledge trivia question with 4 options. '
            'Reply EXACTLY in this format:\n<<question السؤال>>\n'
            '<<options خيار1|خيار2|خيار3|خيار4>>\n<<answer 1>>\n'
            'The answer is the number of the correct option (1-4).',
        'New question. Topics: geography, science, history, sports, Islam.',
      );
      if (!mounted) return;
      if (r.ok) {
        final t = parseTrivia(r.text!);
        if (t != null) {
          item = TriviaItem(t.question, t.options, t.answer);
          break;
        }
      }
    }
    setState(() {
      _loading = false;
      if (item != null) {
        _item = item;
      } else {
        _item = triviaFallback(_qIndex);
        _fallbackUsed = true;
        _note = 'الموديل ما كتب سؤالاً سليماً، جبت سؤالاً من بنك محلي';
      }
    });
  }

  Future<void> _pick(int i) async {
    final item = _item;
    if (item == null || _picked != null || _loading) return;
    setState(() => _picked = i);
    if (i == item.answer) {
      _correct++;
      await widget.points.award(kTriviaCorrectPoints, 'trivia');
      if (mounted) {
        setState(() => _note = 'صح! +$kTriviaCorrectPoints عملات');
      }
    } else {
      setState(() => _note = 'غلط. الجواب: ${item.options[item.answer]}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _qIndex++);
    if (_qIndex < _roundLen) await _next();
  }

  void _restart() {
    setState(() {
      _qIndex = 0;
      _correct = 0;
    });
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = _item;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('أسئلة ثقافية'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'الموديل يكتب السؤال · كل جواب صحيح +$kTriviaCorrectPoints عملات · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (_roundOver) ...[
            Center(
              child: Text(
                'انتهت الجولة: $_correct من $_roundLen صحيحة',
                key: const Key('trivia_result'),
                style: TextStyle(
                  color: p.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: FilledButton.icon(
                key: const Key('trivia_again'),
                onPressed: _restart,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('جولة جديدة'),
              ),
            ),
          ] else if (_loading)
            Center(
              child: Row(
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
                    'الموديل يكتب سؤالاً…',
                    key: const Key('trivia_loading'),
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
                ],
              ),
            )
          else if (item != null) ...[
            Text(
              'سؤال ${_qIndex + 1} من $_roundLen',
              key: const Key('trivia_progress'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            SurfaceCard(
              child: Text(
                item.question,
                key: const Key('trivia_question'),
                style: TextStyle(color: p.ink, fontSize: 16, height: 1.5),
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < 4; i++)
              SurfaceCard(
                key: Key('trivia_opt_$i'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                borderColor: _picked == null
                    ? null
                    : (i == item.answer
                          ? p.emerald
                          : (i == _picked ? p.danger : null)),
                onTap: _picked == null ? () => _pick(i) : null,
                child: Text(
                  item.options[i],
                  style: TextStyle(color: p.ink, fontSize: 14.5),
                ),
              ),
            if (_note.isNotEmpty)
              Center(
                child: Text(
                  _note,
                  key: const Key('trivia_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _fallbackUsed ? p.amber : p.ink,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 12),
          Center(
            child: Text(
              'رصيدك: ${GameCoins.shared.balance} عملة',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
