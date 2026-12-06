import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/game_brain.dart';
import '../../services/games/game_formats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Rock-paper-scissors, best of 3. The model picks with <<pick …>>; a
/// random pick is the announced fallback. Light and offline.
class RpsPage extends StatefulWidget {
  const RpsPage({super.key, required this.points, required this.makeBrain});

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;

  @override
  State<RpsPage> createState() => _RpsPageState();
}

class _RpsPageState extends State<RpsPage> {
  static const _choices = ['حجرة', 'ورقة', 'مقص'];
  static const _icons = {
    'حجرة': Icons.landscape_rounded,
    'ورقة': Icons.description_rounded,
    'مقص': Icons.content_cut_rounded,
  };

  int _me = 0;
  int _it = 0;
  bool _thinking = false;
  String _note = '';
  String _lastResult = '';
  bool _awarded = false;
  GameBrain? _active;
  final _rng = Random();

  @override
  void dispose() {
    _active?.cancel();
    super.dispose();
  }

  bool get _over => _me >= 2 || _it >= 2;

  void _restart() {
    _active?.cancel();
    setState(() {
      _me = 0;
      _it = 0;
      _note = '';
      _lastResult = '';
      _awarded = false;
    });
  }

  Future<void> _play(String mine) async {
    if (_thinking || _over) return;
    setState(() {
      _thinking = true;
      _note = '';
    });
    final brain = widget.makeBrain(temp: 1.0);
    _active = brain;
    String? pick;
    final r = await brain.complete(
      'You play rock-paper-scissors in Arabic. Pick one and reply EXACTLY: '
          '<<pick حجرة>> or <<pick ورقة>> or <<pick مقص>>.',
      'The user picked: $mine. Your pick.',
    );
    if (!mounted) return;
    if (r.ok) pick = parseRpsPick(r.text!);
    var usedFallback = false;
    if (pick == null) {
      pick = _choices[_rng.nextInt(3)];
      usedFallback = true;
    }
    final result = _judge(mine, pick);
    setState(() {
      _thinking = false;
      if (result > 0) {
        _me++;
        _lastResult = 'أنت: $mine — الموديل: $pick · جولتك!';
      } else if (result < 0) {
        _it++;
        _lastResult = 'أنت: $mine — الموديل: $pick · جولة للموديل';
      } else {
        _lastResult = 'أنت: $mine — الموديل: $pick · تعادل';
      }
      if (usedFallback) _note = 'الموديل ما اختار بوضوح، اخترت عنه عشوائياً';
    });
    if (_over && !_awarded) {
      _awarded = true;
      if (_me >= 2) {
        await widget.points.award(kRpsMatchPoints, 'rps');
        if (mounted) {
          setState(() => _note = 'ربحت المباراة! +$kRpsMatchPoints عملات');
        }
      } else if (mounted) {
        setState(() => _note = 'الموديل ربح المباراة. جرّب مرة ثانية');
      }
    }
  }

  int _judge(String a, String b) {
    if (a == b) return 0;
    const beats = {'حجرة': 'مقص', 'ورقة': 'حجرة', 'مقص': 'ورقة'};
    return beats[a] == b ? 1 : -1;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        title: const Text('حجرة ورقة مقص'),
        actions: [
          IconButton(
            key: const Key('rps_new'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _restart,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'أفضل من 3 ضد الموديل · أوفلاين',
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'أنت $_me — $_it الموديل',
              key: const Key('rps_score'),
              style: TextStyle(
                color: p.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final c in _choices)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: SurfaceCard(
                    key: Key('rps_$c'),
                    padding: const EdgeInsets.all(14),
                    margin: EdgeInsets.zero,
                    onTap: _thinking || _over ? null : () => _play(c),
                    child: Column(
                      children: [
                        Icon(_icons[c], color: p.emerald, size: 28),
                        const SizedBox(height: 4),
                        Text(c, style: TextStyle(color: p.ink, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (_thinking)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Center(
                child: Text(
                  'الموديل يختار…',
                  key: const Key('rps_thinking'),
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ),
            ),
          if (_lastResult.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Center(
                child: Text(
                  _lastResult,
                  key: const Key('rps_last'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 13.5),
                ),
              ),
            ),
          if (_note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  _note,
                  key: const Key('rps_note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.amber, fontSize: 13),
                ),
              ),
            ),
          if (_over)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Center(
                child: FilledButton.icon(
                  key: const Key('rps_again'),
                  onPressed: _restart,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('مباراة جديدة'),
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
