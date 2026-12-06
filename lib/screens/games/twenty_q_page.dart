import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// 20 questions: the user thinks of something, the model asks yes/no
/// questions and guesses with <<guess …>>. Free text counts as a question
/// (tolerant). No correct guess within 20 = the user wins.
class TwentyQPage extends StatefulWidget {
  const TwentyQPage({super.key, required this.points, required this.makeBrain});

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<TwentyQPage> createState() => _TwentyQPageState();
}

class _TwentyQPageState extends State<TwentyQPage> {
  static const _maxQ = 20;
  final List<String> _log = [];
  int _qCount = 0;
  bool _thinking = false;
  bool _over = false;
  String _current = '';
  String? _guess;
  String _note = '';
  bool _awarded = false;
  GameBrain? _active;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  void _restart() {
    _active?.cancel();
    setState(() {
      _log.clear();
      _qCount = 0;
      _over = false;
      _current = '';
      _guess = null;
      _note = '';
      _awarded = false;
    });
    _ask();
  }

  Future<void> _ask() async {
    setState(() => _thinking = true);
    final brain = widget.makeBrain(temp: 0.6);
    _active = brain;
    String? text;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        'You play 20 questions in Arabic. Ask ONE yes/no question to narrow '
            'down what the user thinks of. When fairly sure, reply '
            '<<guess التخمين>> instead. Never repeat a question.',
        'History so far:\n${_log.join('\n')}\n'
            'Question number ${_qCount + 1} of $_maxQ.',
      );
      if (!mounted) return;
      if (r.ok && r.text!.trim().isNotEmpty) {
        text = r.text!.trim();
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _thinking = false;
      if (text == null) {
        _note = 'الموديل تعذّر عليه السؤال، حاول مرة ثانية';
        return;
      }
      _note = '';
      final g = parseGuess(text);
      if (g != null) {
        _guess = g;
        _current = 'تخميني: $g';
      } else {
        _qCount++;
        _current = text.replaceAll(RegExp(r'<<[^>]*>>'), '').trim();
      }
    });
    if (_guess == null && _qCount >= _maxQ) await _userWins();
  }

  Future<void> _answer(String a) async {
    if (_thinking || _over) return;
    if (_guess != null) {
      if (a == 'نعم') {
        setState(() {
          _note = 'خمّنت صح! الموديل ربح هالجولة';
          _over = true;
        });
      } else {
        await _userWins();
      }
      return;
    }
    _log.add('س: $_current — ج: $a');
    await _ask();
  }

  Future<void> _userWins() async {
    if (!_awarded) {
      _awarded = true;
      await widget.points.award(kTwentyQWinPoints, 'twentyq');
    }
    if (mounted) {
      setState(() {
        _over = true;
        _note =
            'الموديل ما خمّن خلال $_maxQ سؤالاً — ربحت! +$kTwentyQWinPoints عملة';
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
        title: const Text('٢٠ سؤالاً'),
        actions: [
          IconButton(
            key: const Key('tq_new'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _restart,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'فكّر بشيء والموديل يخمّنه بأسئلة نعم/لا خلال $_maxQ سؤالاً · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Text(
            'السؤال $_qCount من $_maxQ',
            key: const Key('tq_progress'),
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          if (_current.isNotEmpty && !_over)
            SurfaceCard(
              child: Text(
                _current,
                key: const Key('tq_question'),
                style: TextStyle(color: p.ink, fontSize: 16, height: 1.5),
              ),
            ),
          if (_thinking)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  'الموديل يفكّر…',
                  key: const Key('tq_thinking'),
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (!_over && !_thinking && _current.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final a in ['نعم', 'لا', 'ربما'])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilledButton.tonal(
                      key: Key('tq_ans_$a'),
                      onPressed: () => _answer(a),
                      child: Text(a),
                    ),
                  ),
              ],
            ),
          if (_note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Center(
                child: Text(
                  _note,
                  key: const Key('tq_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.amber, fontSize: 13.5),
                ),
              ),
            ),
          if (_over)
            Center(
              child: FilledButton.icon(
                key: const Key('tq_again'),
                onPressed: _restart,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('جولة جديدة'),
              ),
            ),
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
