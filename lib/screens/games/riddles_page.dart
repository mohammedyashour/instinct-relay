import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/arabic_text.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Riddles: the model asks, the user solves. Local normalized matching
/// first; the model judges only when local matching is unsure. Fallback:
/// a local riddle bank, announced.
class RiddlesPage extends StatefulWidget {
  const RiddlesPage({super.key, required this.points, required this.makeBrain});

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<RiddlesPage> createState() => _RiddlesPageState();
}

class _RiddlesPageState extends State<RiddlesPage> {
  final _input = TextEditingController();
  String _riddle = '';
  String _answer = '';
  bool _loading = false;
  bool _solved = false;
  String _note = '';
  int _rounds = 0;
  GameBrain? _active;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _active?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    _active?.cancel();
    setState(() {
      _loading = true;
      _solved = false;
      _note = '';
      _riddle = '';
      _answer = '';
      _input.clear();
    });
    final brain = widget.makeBrain(temp: 0.8);
    _active = brain;
    ParsedRiddle? item;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        'You ask one Arabic riddle with a short answer. Reply EXACTLY:\n'
            '<<riddle اللغز>>\n<<answer الجواب>>',
        'New riddle.',
      );
      if (!mounted) return;
      if (r.ok) {
        item = parseRiddle(r.text!);
        if (item != null) break;
      }
    }
    setState(() {
      _loading = false;
      if (item != null) {
        _riddle = item!.riddle;
        _answer = item.answer;
      } else {
        final f = riddleFallback(_rounds++);
        _riddle = f.riddle;
        _answer = f.answer;
        _note = 'الموديل ما جاب لغزاً سليماً، جبت لغزاً من بنك محلي';
      }
    });
  }

  Future<void> _check() async {
    final guess = _input.text.trim();
    if (guess.isEmpty || _solved || _loading) return;
    if (arabicAnswerMatches(guess, _answer)) {
      await _win();
      return;
    }
    // unsure locally: ask the model to judge once
    setState(() => _loading = true);
    final brain = widget.makeBrain(temp: 0.1);
    _active = brain;
    final r = await brain.complete(
      'You judge a riddle answer. Reply EXACTLY <<judge نعم>> when the '
          'user answer means the same as the correct answer, else <<judge لا>>.',
      'اللغز: $_riddle\nالجواب الصحيح: $_answer\nجواب المستخدم: $guess',
    );
    if (!mounted) return;
    final verdict = r.ok ? parseJudge(r.text!) : null;
    setState(() => _loading = false);
    if (verdict == true) {
      await _win();
    } else if (verdict == false) {
      setState(() => _note = 'مو صحيح، جرّب مرة ثانية');
    } else {
      setState(() => _note = 'تعذّر التحقق من جوابك. الجواب كان: $_answer');
      _solved = true;
    }
  }

  Future<void> _win() async {
    _solved = true;
    await widget.points.award(kRiddlePoints, 'riddle');
    if (mounted) {
      setState(() => _note = 'صحيح! +$kRiddlePoints عملات');
    }
  }

  void _reveal() {
    setState(() {
      _note = 'الجواب: $_answer';
      _solved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(backgroundColor: p.canvas, title: const Text('ألغاز')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'الموديل يلغّز وأنت تحل · كل حل +$kRiddlePoints عملات · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (_loading && _riddle.isEmpty)
            Center(
              child: Text(
                'الموديل يجهّز لغزاً…',
                key: const Key('riddle_loading'),
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            )
          else ...[
            SurfaceCard(
              child: Text(
                _riddle,
                key: const Key('riddle_text'),
                style: TextStyle(color: p.ink, fontSize: 16, height: 1.6),
              ),
            ),
            const SizedBox(height: 10),
            if (!_solved) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('riddle_input'),
                      controller: _input,
                      decoration: const InputDecoration(hintText: 'جوابك…'),
                      onSubmitted: (_) => _check(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('riddle_check'),
                    onPressed: _loading ? null : _check,
                    child: const Text('تحقق'),
                  ),
                ],
              ),
              TextButton(
                key: const Key('riddle_reveal'),
                onPressed: _reveal,
                child: const Text('أظهر الجواب'),
              ),
            ] else
              Center(
                child: FilledButton.icon(
                  key: const Key('riddle_next'),
                  onPressed: _next,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: const Text('لغز جديد'),
                ),
              ),
            if (_note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: Text(
                    _note,
                    key: const Key('riddle_note'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.amber, fontSize: 13),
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
