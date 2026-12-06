import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/arabic_text.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Last-letter word chain (Arabic): each word starts with the last letter
/// of the previous one. The model replies with <<word …>>; fallback is a
/// local bank word, and when even the bank has none the user wins the round.
class WordChainPage extends StatefulWidget {
  const WordChainPage({
    super.key,
    required this.points,
    required this.makeBrain,
  });

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<WordChainPage> createState() => _WordChainPageState();
}

class _WordChainPageState extends State<WordChainPage> {
  final _input = TextEditingController();
  final List<String> _chain = [];
  final Set<String> _used = {};
  bool _thinking = false;
  bool _over = false;
  String _note = '';
  bool _awarded = false;
  GameBrain? _active;

  @override
  void dispose() {
    _active?.cancel();
    _input.dispose();
    super.dispose();
  }

  String get _needLetter => _chain.isEmpty ? '' : lastLetterOf(_chain.last);

  void _restart() {
    _active?.cancel();
    setState(() {
      _chain.clear();
      _used.clear();
      _over = false;
      _note = '';
      _awarded = false;
      _input.clear();
    });
  }

  Future<void> _play() async {
    final w = _input.text.trim();
    if (w.isEmpty || _thinking || _over) return;
    if (!isArabicWord(w)) {
      setState(() => _note = 'اكتب كلمة عربية واحدة');
      return;
    }
    final nw = normalizeArabic(w);
    if (_used.contains(nw)) {
      setState(() => _note = 'هالكلمة انقالت بهالجولة');
      return;
    }
    if (_needLetter.isNotEmpty && firstLetterOf(w) != _needLetter) {
      setState(() => _note = 'لازم تبدأ بحرف «$_needLetter»');
      return;
    }
    setState(() {
      _chain.add(w);
      _used.add(nw);
      _note = '';
      _input.clear();
      _thinking = true;
    });
    await widget.points.award(kChainWordPoints, 'chain:word');
    await _modelReply();
  }

  Future<void> _modelReply() async {
    final letter = _needLetter;
    final brain = widget.makeBrain(temp: 0.8);
    _active = brain;
    String? reply;
    for (var attempt = 0; attempt < 2; attempt++) {
      final r = await brain.complete(
        'You play the Arabic last-letter word chain. Reply with EXACTLY one '
            'Arabic word starting with the required letter, never a used word: '
            '<<word الكلمة>>',
        'الحرف المطلوب: «$letter». الكلمات المستعملة: ${_chain.join('، ')}.',
      );
      if (!mounted) return;
      if (r.ok) {
        final w = parseArabicWord(r.text!);
        if (w != null &&
            firstLetterOf(w) == letter &&
            !_used.contains(normalizeArabic(w))) {
          reply = w;
          break;
        }
      }
    }
    if (!mounted) return;
    if (reply != null) {
      setState(() {
        _chain.add(reply!);
        _used.add(normalizeArabic(reply));
        _thinking = false;
      });
      return;
    }
    final local = chainFallback(letter, _used);
    if (local != null) {
      setState(() {
        _chain.add(local);
        _used.add(normalizeArabic(local));
        _thinking = false;
        _note = 'الموديل ما جاب كلمة سليمة، لعبت عنه من قائمة محلية';
      });
      return;
    }
    // even the bank has nothing: the user wins the round
    _over = true;
    _thinking = false;
    if (!_awarded) {
      _awarded = true;
      await widget.points.award(kChainRoundPoints, 'chain:round');
    }
    if (mounted) {
      setState(() {
        _note =
            'ما في كلمة تبدأ بـ«$letter» — ربحت الجولة! +$kChainRoundPoints عملة';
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
        title: const Text('آخر حرف'),
        actions: [
          IconButton(
            key: const Key('chain_new'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _restart,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'كل كلمة تبدأ بآخر حرف من اللي قبلها · +$kChainWordPoints لكل كلمة · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (_chain.isNotEmpty)
            SurfaceCard(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _chain.length; i++)
                    Chip(
                      key: Key('chain_word_$i'),
                      label: Text(_chain[i]),
                      backgroundColor: i.isOdd
                          ? p.indigo.withValues(alpha: 0.15)
                          : p.emerald.withValues(alpha: 0.15),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          if (!_over) ...[
            if (_needLetter.isNotEmpty)
              Center(
                child: Text(
                  'كلمة تبدأ بـ «$_needLetter»',
                  key: const Key('chain_need'),
                  style: TextStyle(
                    color: p.emerald,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              Center(
                child: Text(
                  'ابدأ بأي كلمة عربية',
                  key: const Key('chain_need'),
                  style: TextStyle(color: p.ink, fontSize: 14),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('chain_input'),
                    controller: _input,
                    decoration: const InputDecoration(hintText: 'كلمتك…'),
                    onSubmitted: (_) => _play(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('chain_send'),
                  onPressed: _thinking ? null : _play,
                  child: const Text('العب'),
                ),
              ],
            ),
            if (_thinking)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: Text(
                    'الموديل يفكّر بكلمة…',
                    key: const Key('chain_thinking'),
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
                ),
              ),
          ] else
            Center(
              child: FilledButton.icon(
                key: const Key('chain_again'),
                onPressed: _restart,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('جولة جديدة'),
              ),
            ),
          if (_note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  _note,
                  key: const Key('chain_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.amber, fontSize: 13),
                ),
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
