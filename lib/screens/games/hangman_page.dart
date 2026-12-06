import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/arabic_text.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

const _letters = [
  'ا',
  'ب',
  'ت',
  'ث',
  'ج',
  'ح',
  'خ',
  'د',
  'ذ',
  'ر',
  'ز',
  'س',
  'ش',
  'ص',
  'ض',
  'ط',
  'ظ',
  'ع',
  'غ',
  'ف',
  'ق',
  'ك',
  'ل',
  'م',
  'ن',
  'ه',
  'و',
  'ي',
];

/// Hangman: the model picks an Arabic word, the user guesses letters.
/// Fallback: a local word bank, announced. Offline only.
class HangmanPage extends StatefulWidget {
  const HangmanPage({super.key, required this.points, required this.makeBrain});

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<HangmanPage> createState() => _HangmanPageState();
}

class _HangmanPageState extends State<HangmanPage> {
  String _word = '';
  final Set<String> _guessed = {};
  int _wrong = 0;
  bool _loading = false;
  String _note = '';
  bool _awarded = false;
  GameBrain? _active;
  int _rounds = 0;

  static const _maxWrong = 6;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  bool get _won =>
      _word.isNotEmpty &&
      normalizeArabic(_word).split('').every((l) => _guessed.contains(l));
  bool get _lost => _wrong >= _maxWrong;
  bool get _over => _won || _lost;

  Future<void> _newRound() async {
    _active?.cancel();
    setState(() {
      _word = '';
      _guessed.clear();
      _wrong = 0;
      _note = '';
      _loading = true;
      _awarded = false;
    });
    final brain = widget.makeBrain(temp: 0.9);
    _active = brain;
    String? word;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        'You pick one Arabic word for a hangman game. Common noun, 3-7 '
            'letters, no diacritics. Reply with EXACTLY: <<word الكلمة>>',
        'Pick the word.',
      );
      if (!mounted) return;
      word = r.ok ? parseArabicWord(r.text!) : null;
      if (word != null) break;
    }
    setState(() {
      _loading = false;
      if (word != null) {
        _word = word;
      } else {
        _word = hangmanFallback(_rounds++);
        _note = 'الموديل ما اختار كلمة، اخترت واحدة من قائمة محلية';
      }
    });
  }

  Future<void> _guess(String letter) async {
    if (_over || _loading || _guessed.contains(letter)) return;
    setState(() {
      _guessed.add(letter);
      if (!normalizeArabic(_word).contains(letter)) _wrong++;
    });
    if (_won && !_awarded) {
      _awarded = true;
      await widget.points.award(kHangmanWinPoints, 'hangman');
      if (mounted) {
        setState(() => _note = 'ربحت! +$kHangmanWinPoints عملة');
      }
    } else if (_lost) {
      setState(() => _note = 'خسرت. الكلمة كانت: $_word');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final norm = normalizeArabic(_word);
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('خمّن الكلمة'),
        actions: [
          IconButton(
            key: const Key('hm_new'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _newRound,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'الموديل يختار كلمة وأنت تخمّن حرفاً حرفاً · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          if (_loading)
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
                    'الموديل يختار كلمة…',
                    key: const Key('hm_loading'),
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
                ],
              ),
            )
          else ...[
            Center(
              child: Text(
                'الأخطاء: $_wrong / $_maxWrong',
                key: const Key('hm_wrong'),
                style: TextStyle(
                  color: _wrong > 3 ? p.danger : p.muted,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Wrap(
                spacing: 8,
                children: [
                  for (var i = 0; i < norm.length; i++)
                    Text(
                      _guessed.contains(norm[i]) || _lost ? norm[i] : 'ـ',
                      key: Key('hm_slot_$i'),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Center(
                  child: Text(
                    _note,
                    key: const Key('hm_note'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.amber, fontSize: 13),
                  ),
                ),
              ),
            if (!_over)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final l in _letters)
                    ActionChip(
                      key: Key('hm_letter_$l'),
                      label: Text(l),
                      onPressed: _guessed.contains(l) ? null : () => _guess(l),
                    ),
                ],
              )
            else
              Center(
                child: FilledButton.icon(
                  key: const Key('hm_again'),
                  onPressed: _newRound,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('كلمة جديدة'),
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
