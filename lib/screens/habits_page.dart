import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/game_points.dart';
import '../services/relay_api.dart';
import '../services/safe_call.dart';
import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/ui_kit.dart';

class HabitsPage extends StatelessWidget {
  const HabitsPage({super.key, required this.data, required this.onChanged});

  final Map<String, dynamic> data;
  final VoidCallback onChanged;

  static const keys = ['p', 's', 'g', 'm'];
  static const names = [
    'الصلاة بوقتها',
    '11,000 خطوة',
    'النادي',
    'تسجيل الوجبات',
  ];
  static const icons = [
    Icons.mosque_rounded,
    Icons.directions_walk_rounded,
    Icons.fitness_center_rounded,
    Icons.restaurant_menu_rounded,
  ];
  static const pointsReward = ['+15 نقطة', '+10 نقاط', '+10 نقاط', '+10 نقاط'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isMuslim = (data['religion']?.toString() ?? 'muslim') != 'christian';
    final visibleIndices = isMuslim ? const [0, 1, 2, 3] : const [1, 2, 3];
    final habits = data['habits'] is Map
        ? Map<String, dynamic>.from(data['habits'] as Map)
        : <String, dynamic>{};
    // Unified wallet: level math uses lifetime earnings; the visible
    // counter shows the same spendable balance as the shop and Phoenix.
    final lifetime = GamePoints.shared.lifetime;
    final points = GamePoints.shared.total;
    var completed = 0;
    for (final idx in visibleIndices) {
      if ((habits[keys[idx]] as Map?)?['state'] == 1) completed++;
    }

    final mood = FanakProgression.inferMood(
      completedToday: completed,
      totalHabits: visibleIndices.length,
    );
    final level = FanakProgression.levelOf(lifetime);
    final progress = FanakProgression.progressToNext(lifetime);
    final remaining = FanakProgression.pointsToNext(lifetime);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        const PageHeader(
          title: 'عاداتك',
          subtitle: 'الاستمرارية أهم من الكمال',
          padding: EdgeInsets.fromLTRB(2, 4, 2, 14),
        ),
        // Fanak companion level card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [p.heroStart, p.heroMid, p.heroEnd],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Center(
                  child: FanakMascot(points: points, mood: mood, size: 70),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6C578)
                                .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'المستوى $level · ${FanakProgression.titleForLevel(level)}',
                            style: const TextStyle(
                              color: Color(0xFFF6C578),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      FanakProgression.quote(mood, lifetime + completed),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        color: const Color(0xFF9DF5C6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      remaining == null
                          ? 'رصيدك $points نقطة · وصلت لأعلى مستوى!'
                          : 'رصيدك $points نقطة · باقي $remaining للمستوى التالي',
                      style: const TextStyle(
                        color: Color(0xFFD5E9DF),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Daily completion card
        SurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: completed / visibleIndices.length,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: p.mintSoft,
                      color: completed == visibleIndices.length
                          ? p.amber
                          : p.emerald,
                    ),
                    Text(
                      '$completed/${visibleIndices.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: p.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      completed == visibleIndices.length
                          ? 'أنهيت عادات اليوم كلها!'
                          : 'إنجاز اليوم',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      completed == visibleIndices.length
                          ? 'حصلت على مكافأة اليوم الكامل (+20 نقطة).'
                          : isMuslim
                          ? 'أكمل العادات الأربع لتحصل على +20 نقطة إضافية.'
                          : 'أكمل العادات الثلاث لتحصل على +20 نقطة إضافية.',
                      style: TextStyle(
                        color: p.muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle(
          title: 'عادات اليوم',
          subtitle: 'سجّل إنجازك أو اختر يوم راحة للحفاظ على السلسلة',
        ),
        const SizedBox(height: 12),
        ...visibleIndices.map((i) {
          final row = habits[keys[i]] is Map
              ? Map<String, dynamic>.from(habits[keys[i]] as Map)
              : <String, dynamic>{};
          final state = row['state'] is num ? (row['state'] as num).toInt() : 0;
          final streak = row['streak'] ?? 0;
          final isDone = state == 1;
          final isRest = state == 2;

          return Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: SurfaceCard(
              padding: const EdgeInsets.all(14),
              borderColor: isDone
                  ? p.emerald.withValues(alpha: 0.4)
                  : isRest
                  ? p.amber.withValues(alpha: 0.4)
                  : p.line,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDone
                          ? p.mintSoft
                          : isRest
                          ? p.amberSoft
                          : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      icons[i],
                      color: isDone
                          ? p.emerald
                          : isRest
                          ? p.amber
                          : p.muted,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                names[i],
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                pointsReward[i],
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 14,
                              color: (streak is num && streak > 0)
                                  ? p.amber
                                  : p.muted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                isDone
                                    ? 'تمت اليوم · سلسلة $streak يوم'
                                    : isRest
                                    ? 'يوم راحة · سلسلة $streak يوم'
                                    : 'سلسلة $streak يوم',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDone
                                      ? p.emerald
                                      : isRest
                                      ? p.amber
                                      : p.muted,
                                  fontWeight: (isDone || isRest)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isDone)
                    PressableScale(
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        await safeCall(
                          () => RelayApi.setHabit(keys[i], isRest ? 0 : 2),
                          <String, dynamic>{},
                        );
                        onChanged();
                      },
                      child: Tooltip(
                        message: isRest ? 'إلغاء الراحة' : 'تحديد كيوم راحة',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isRest ? p.amberSoft : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isRest ? 'إلغاء' : 'راحة',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isRest ? p.amber : p.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  PressableScale(
                    onTap: () async {
                      HapticFeedback.mediumImpact();
                      await safeCall(
                        () => RelayApi.setHabit(keys[i], isDone ? 0 : 1),
                        <String, dynamic>{},
                      );
                      onChanged();
                    },
                    child: AnimatedContainer(
                      duration: RelayMotion.fast,
                      curve: RelayMotion.easeOut,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: isDone ? p.emerald : p.mintSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isDone ? Icons.check_rounded : Icons.done_rounded,
                            size: 17,
                            color: isDone
                                ? (p.isDark
                                      ? const Color(0xFF06251C)
                                      : Colors.white)
                                : p.emerald,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isDone ? 'تمت' : 'تم',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: isDone
                                  ? (p.isDark
                                        ? const Color(0xFF06251C)
                                        : Colors.white)
                                  : p.emerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => RelayApi.whatsapp('ملخص عاداتي لهذا الأسبوع'),
          icon: const Icon(Icons.ios_share_rounded, size: 19),
          label: const Text('شارك ملخص الأسبوع عبر واتساب'),
        ),
      ],
    );
  }
}
