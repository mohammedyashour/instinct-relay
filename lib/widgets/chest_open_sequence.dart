import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/box_sequence.dart';
import '../services/box_sounds.dart';
import '../services/shop.dart';
import 'box_stage_3d.dart';

/// Full opening sequence for a chest that was ALREADY bought (the reward is
/// known and paid). idle -> tap -> rattle -> burst -> open -> reveal, then the
/// dialog pops itself and the caller shows the reward card.
class ChestOpenSequence extends StatefulWidget {
  const ChestOpenSequence({
    super.key,
    required this.tier,
    required this.reward,
    this.sounds,
    this.loader,
    this.enable3d = true,
  });

  final ChestTier tier;
  final ChestReward reward;
  final BoxSoundSink? sounds;
  final BoxNodeLoader? loader;
  final bool enable3d;

  @override
  State<ChestOpenSequence> createState() => _ChestOpenSequenceState();
}

class _ChestOpenSequenceState extends State<ChestOpenSequence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  final ValueNotifier<int?> _ms = ValueNotifier<int?>(null);
  late final BoxSoundSink _sounds;
  late final bool _ownsSounds;
  int _lastMs = -1;
  int _taps = 0;
  bool _started = false;
  bool _done = false;

  late final bool _premium;

  @override
  void initState() {
    super.initState();
    _premium = isPremiumReveal(rewardRarity(widget.reward));
    _ownsSounds = widget.sounds == null;
    _sounds = widget.sounds ?? BoxSounds();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: BoxTimings.revealAt + 200),
    )..addListener(_onTick);
  }

  void _onTick() {
    final now = (_c.value * _c.duration!.inMilliseconds).round();
    for (final cue in cuesBetween(_lastMs, now, premium: _premium)) {
      if (cue == BoxCue.burst) _sounds.stopLoop();
      _sounds.play(cue);
    }
    if (now >= BoxTimings.burstAt && _lastMs < BoxTimings.burstAt) {
      HapticFeedback.mediumImpact();
    }
    _lastMs = now;
    _ms.value = now;
    if (!_done && boxPhaseAt(now) == BoxPhase.reveal) {
      _done = true;
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  void _tap() {
    if (!_started) {
      _started = true;
      _lastMs = -1;
      _c.forward();
      return;
    }
    if (boxPhaseAt(_ms.value) == BoxPhase.rattle) {
      setState(() => _taps++);
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _sounds.stopLoop();
    _c.dispose();
    _ms.dispose();
    if (_ownsSounds) _sounds.dispose();
    super.dispose();
  }

  Widget _fallbackBox() => ValueListenableBuilder<int?>(
    valueListenable: _ms,
    builder: (context, ms, _) {
      final phase = boxPhaseAt(ms);
      final shake = ms != null && phase == BoxPhase.rattle
          ? rattleAngleAt(ms, extraTaps: _taps)
          : 0.0;
      final glow = glowAt(ms);
      final open = phase == BoxPhase.opening || phase == BoxPhase.reveal;
      return Stack(
        alignment: Alignment.center,
        children: [
          if (glow > 0)
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFF3B0).withValues(alpha: glow),
                    const Color(0xFFFFE082).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          Transform.rotate(
            angle: shake,
            child: Text(
              open ? '✨' : widget.tier.emoji,
              style: const TextStyle(fontSize: 110),
            ),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final asset = boxAssetForTier(widget.tier.id);
    return Dialog(
      key: const Key('chest_sequence'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GestureDetector(
        key: const Key('box_tap_area'),
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.enable3d
                ? BoxStage3D(
                    asset: asset,
                    elapsedMs: _ms,
                    size: 280,
                    extraTaps: _taps,
                    loader: widget.loader,
                    fallback: _fallbackBox(),
                  )
                : SizedBox(width: 280, height: 280, child: _fallbackBox()),
            const SizedBox(height: 8),
            ValueListenableBuilder<int?>(
              valueListenable: _ms,
              builder: (context, ms, _) => Text(
                ms == null ? 'اضغط لفتح الصندوق' : 'تفتح...',
                key: const Key('box_prompt'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
