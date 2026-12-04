import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/ui_kit.dart';

/// Icon for the item unlocked at [level] (index 0 = level 1, nothing to unlock).
IconData fanakItemIcon(int level) => switch (level) {
      2 => Icons.checkroom_rounded,
      3 => Icons.sports_rounded,
      4 => Icons.military_tech_rounded,
      5 => Icons.shield_rounded,
      6 => Icons.workspace_premium_rounded,
      _ => Icons.pets_rounded,
    };

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: p.line),
        ),
        child: Icon(Icons.arrow_forward_rounded, color: p.ink, size: 20),
      ),
    );
  }
}

/// Six levels computed from points, with progress to the next one and the item each level unlocks.
class LevelsPage extends StatelessWidget {
  const LevelsPage({super.key, required this.points, required this.onBack});

  final int points;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final level = FanakProgression.levelOf(points);
    final toNext = FanakProgression.pointsToNext(points);
    final maxed = level >= FanakProgression.thresholds.length;
    return Column(
      children: [
        PageHeader(
          title: 'المستويات',
          subtitle: 'نقاطك تفتح مكافآت جديدة لفنك',
          leading: _BackButton(onTap: onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              SurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    FanakMascot(points: points, size: 84),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'المستوى $level · ${FanakProgression.titleForLevel(level)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$points نقطة',
                            style: TextStyle(fontSize: 13, color: p.muted),
                          ),
                          const SizedBox(height: 10),
                          _ProgressBar(value: FanakProgression.progressToNext(points)),
                          const SizedBox(height: 6),
                          Text(
                            maxed
                                ? 'وصلت لأعلى مستوى، ما شاء الله!'
                                : 'باقي $toNext نقطة للمستوى ${level + 1}',
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < FanakProgression.thresholds.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LevelRow(
                    number: i + 1,
                    unlocked: level >= i + 1,
                    current: level == i + 1,
                    needed: FanakProgression.thresholds[i],
                    progress: level == i + 1 ? FanakProgression.progressToNext(points) : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: 9,
        backgroundColor: p.line,
        valueColor: AlwaysStoppedAnimation(p.emerald),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.number,
    required this.unlocked,
    required this.current,
    required this.needed,
    required this.progress,
  });

  final int number;
  final bool unlocked;
  final bool current;
  final int needed;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = unlocked ? p.emerald : p.muted;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      color: current ? p.mintSoft : null,
      borderColor: current ? p.emerald : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: unlocked ? p.emerald : p.surfaceAlt,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: unlocked && !current
                ? Icon(
                    Icons.check_rounded,
                    color: p.isDark ? const Color(0xFF06251C) : Colors.white,
                  )
                : Text(
                    '$number',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: unlocked
                          ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                          : p.muted,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FanakProgression.titleForLevel(number),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: unlocked ? p.ink : p.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(fanakItemIcon(number), size: 15, color: color),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        number == 1
                            ? 'نقطة البداية'
                            : 'يفتح: ${FanakProgression.unlockForLevel(number)}',
                        style: TextStyle(fontSize: 12.5, color: color),
                      ),
                    ),
                  ],
                ),
                if (progress != null && number < FanakProgression.thresholds.length) ...[
                  const SizedBox(height: 8),
                  _ProgressBar(value: progress!),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(
                unlocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                size: 18,
                color: color,
              ),
              const SizedBox(height: 4),
              Text(
                number == 1 ? 'مجاني' : '$needed نقطة',
                style: TextStyle(fontSize: 11.5, color: p.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
