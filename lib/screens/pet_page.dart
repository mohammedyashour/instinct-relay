import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/ui_kit.dart';

/// The pet page: Fanak at its current level, progress to the next level and the list of levels with what each one unlocks.
class PetPage extends StatelessWidget {
  const PetPage({
    super.key,
    required this.points,
    required this.onBack,
    this.completedToday = 0,
    this.totalHabits = 0,
  });

  final int points;
  final int completedToday;
  final int totalHabits;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final level = FanakProgression.levelOf(points);
    final mood = FanakProgression.inferMood(
      completedToday: completedToday,
      totalHabits: totalHabits,
    );
    final toNext = FanakProgression.pointsToNext(points);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Row(
          children: [
            PressableScale(
              onTap: onBack,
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
            ),
            const SizedBox(width: 12),
            Text(
              'فنك',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: p.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              FanakMascot(points: points, mood: mood, size: 170),
              const SizedBox(height: 10),
              Text(
                FanakProgression.titleForLevel(level),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'المستوى $level  ·  $points نقطة',
                style: TextStyle(fontSize: 13, color: p.ink.withOpacity(0.65)),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: FanakProgression.progressToNext(points),
                  minHeight: 10,
                  backgroundColor: p.mintSoft,
                  valueColor: AlwaysStoppedAnimation<Color>(p.emerald),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                toNext == null
                    ? 'وصلت لأعلى مستوى'
                    : 'باقي $toNext نقطة للمستوى التالي',
                style: TextStyle(fontSize: 12.5, color: p.ink.withOpacity(0.65)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'المستويات',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < FanakProgression.levelNames.length; i++) ...[
          SurfaceCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  i + 1 <= level
                      ? Icons.check_circle_rounded
                      : Icons.lock_outline_rounded,
                  color: i + 1 <= level ? p.emerald : p.ink.withOpacity(0.35),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'المستوى ${i + 1}: ${FanakProgression.levelNames[i]}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        'يفتح: ${FanakProgression.unlocks[i]}  ·  من ${FanakProgression.thresholds[i]} نقطة',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.ink.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
