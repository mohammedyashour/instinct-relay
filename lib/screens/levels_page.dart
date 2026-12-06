import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

/// Six levels computed from points, with progress to the next one, custom reward
/// artwork, and live preview of any level's look.
class LevelsPage extends StatefulWidget {
  const LevelsPage({super.key, required this.points, required this.onBack});

  final int points;
  final VoidCallback onBack;

  @override
  State<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends State<LevelsPage> {
  int? _previewLevel;

  void _togglePreview(int lv) {
    HapticFeedback.selectionClick();
    setState(() {
      _previewLevel = _previewLevel == lv ? null : lv;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final actualLevel = FanakProgression.levelOf(widget.points);
    final shownLevel = _previewLevel ?? actualLevel;
    final toNext = FanakProgression.pointsToNext(widget.points);
    final maxed = actualLevel >= FanakProgression.thresholds.length;
    final previewActive = _previewLevel != null;

    final bgGradient = p.isDark
        ? const [Color(0xFF0A241D), Color(0xFF0B1613), Color(0xFF0A110E)]
        : const [Color(0xFFCDEEE0), Color(0xFFE7F7F0), Color(0xFFF6FBF9)];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bgGradient,
        ),
      ),
      child: Stack(
        children: [
          // Soft botanical leaves & sparkles atmosphere
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _AtmospherePainter(isDark: p.isDark),
              ),
            ),
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    RoundBackButton(onTap: widget.onBack),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'المستويات',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'تفاعلك يفتح مكافآت جديدة لفنك',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
                  children: [
                    _HeroLevelCard(
                      points: widget.points,
                      actualLevel: actualLevel,
                      shownLevel: shownLevel,
                      previewActive: previewActive,
                      maxed: maxed,
                      toNext: toNext,
                      onClearPreview: () => setState(() => _previewLevel = null),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < FanakProgression.thresholds.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: _LevelRow(
                          number: i + 1,
                          unlocked: actualLevel >= i + 1,
                          current: actualLevel == i + 1,
                          previewing: _previewLevel == i + 1,
                          needed: FanakProgression.thresholds[i],
                          progress: actualLevel == i + 1
                              ? FanakProgression.progressToNext(widget.points)
                              : null,
                          onTap: () => _togglePreview(i + 1),
                        ),
                      ),
                    const SizedBox(height: 6),
                    const _KeepGoingBanner(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroLevelCard extends StatelessWidget {
  const _HeroLevelCard({
    required this.points,
    required this.actualLevel,
    required this.shownLevel,
    required this.previewActive,
    required this.maxed,
    required this.toNext,
    required this.onClearPreview,
  });

  final int points;
  final int actualLevel;
  final int shownLevel;
  final bool previewActive;
  final bool maxed;
  final int? toNext;
  final VoidCallback onClearPreview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final progress = FanakProgression.progressToNext(points);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: previewActive
                  ? p.amber.withValues(alpha: 0.7)
                  : (p.isDark ? p.line : Colors.white.withValues(alpha: 0.9)),
              width: previewActive ? 1.6 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: p.emeraldDeep.withValues(alpha: p.isDark ? 0.35 : 0.10),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Portrait box with live FanakMascot (shows previewed level look!)
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: p.isDark
                                ? const [Color(0xFF163D31), Color(0xFF0E2920)]
                                : const [Color(0xFFE7F7EF), Color(0xFFD2F0E2)],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: p.emerald.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Center(
                          child: FanakMascot(
                            points: points,
                            overrideLevel: shownLevel,
                            overrideOutfit: {
                              for (var k = 2; k <= shownLevel; k++) k,
                            },
                            mood: previewActive
                                ? FanakMood.cheer
                                : FanakMood.happy,
                            size: 80,
                          ),
                        ),
                      ),
                      Positioned(
                        top: -12,
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          color: const Color(0xFFF5B727),
                          size: 22,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF19936D),
                                    Color(0xFF0E6B53),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Color(0xFFFCD34D),
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'المستوى $shownLevel',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (previewActive)
                              GestureDetector(
                                onTap: onClearPreview,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.amberSoft,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'معاينة ✕',
                                        style: TextStyle(
                                          color: p.amber,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          FanakProgression.titleForLevel(shownLevel),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              size: 16,
                              color: Color(0xFFF5B727),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$points نقطة',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.muted,
                              ),
                            ),
                            if (previewActive && shownLevel > 1) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '· ${FanakProgression.unlockForLevel(shownLevel)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.emerald,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ProgressBar(value: progress),
              const SizedBox(height: 7),
              Text(
                maxed
                    ? 'وصلت لأعلى مستوى، ما شاء الله!'
                    : 'باقي $toNext نقطة للمستوى ${actualLevel + 1}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
          ),
        ),
        // Peeking mascot artwork on the far top-end corner like the reference design
        PositionedDirectional(
          end: 8,
          top: -32,
          child: IgnorePointer(
            child: Image.asset(
              'assets/images/fanak_hero.png',
              width: 72,
              height: 72,
              fit: BoxFit.contain,
            ),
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
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      height: 11,
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.isDark ? p.line : const Color(0xFFE3F0EA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: LayoutBuilder(
        builder: (context, c) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: math.max(clamped > 0 ? 18.0 : 0.0, c.maxWidth * clamped),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3FD598), Color(0xFF128C66)],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF199E72).withValues(alpha: 0.3),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.number,
    required this.unlocked,
    required this.current,
    required this.previewing,
    required this.needed,
    required this.progress,
    required this.onTap,
  });

  final int number;
  final bool unlocked;
  final bool current;
  final bool previewing;
  final int needed;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activeGlow = current || previewing;
    final cardColor = previewing
        ? p.amberSoft
        : current
        ? (p.isDark ? p.mintSoft : const Color(0xFFE0F5EA))
        : p.surface;

    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: previewing
                ? p.amber
                : current
                ? p.emerald.withValues(alpha: 0.65)
                : (p.isDark ? p.line : const Color(0xFFE6EFEA)),
            width: activeGlow ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: current
                  ? p.emerald.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: p.isDark ? 0.2 : 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Glossy level badge
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: unlocked
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF3AD296), Color(0xFF0E7A5B)],
                      )
                    : null,
                color: unlocked
                    ? null
                    : (p.isDark ? p.surfaceAlt : const Color(0xFFEAF2EE)),
                boxShadow: unlocked
                    ? [
                        BoxShadow(
                          color: const Color(0xFF16A073).withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$number',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      height: 1.0,
                      color: unlocked ? Colors.white : p.muted,
                    ),
                  ),
                  if (unlocked)
                    const Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: Color(0xFFFCD34D),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Reward illustration thumbnail
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: unlocked
                    ? Colors.white.withValues(alpha: p.isDark ? 0.12 : 0.85)
                    : (p.isDark ? p.surfaceAlt : const Color(0xFFF3F7F5)),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(
                child: CustomPaint(
                  size: const Size(26, 26),
                  painter: _RewardItemPainter(level: number),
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
                      fontSize: 15,
                      color: unlocked ? p.ink : p.ink.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        fanakItemIcon(number),
                        size: 14,
                        color: unlocked ? p.emerald : p.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          number == 1
                              ? 'نقطة البداية'
                              : 'يكتسب: ${FanakProgression.unlockForLevel(number)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: unlocked ? p.emerald : p.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (progress != null &&
                      number < FanakProgression.thresholds.length) ...[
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      unlocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                      size: 16,
                      color: unlocked ? p.emerald : p.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      number == 1
                          ? 'مجاني'
                          : (unlocked ? 'مفتوح' : 'تحتاج: $needed نقطة'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: unlocked ? p.emerald : p.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: previewing
                        ? p.amber
                        : (p.isDark ? p.surfaceAlt : const Color(0xFFEAF5F0)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    previewing ? 'يُعاين الآن' : 'معاينة',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: previewing ? Colors.white : p.emerald,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KeepGoingBanner extends StatelessWidget {
  const _KeepGoingBanner();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.isDark ? p.line : const Color(0xFFE3F0E9),
        ),
        boxShadow: [
          BoxShadow(
            color: p.emeraldDeep.withValues(alpha: p.isDark ? 0.25 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.isDark ? p.mintSoft : const Color(0xFFEAF8F1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: Color(0xFFF5B727),
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'استمر في التفاعل!',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'لتحصل على المزيد من المستويات والمكافآت',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.trending_up_rounded, color: p.emerald, size: 22),
        ],
      ),
    );
  }
}

class _RewardItemPainter extends CustomPainter {
  _RewardItemPainter({required this.level});
  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 28.0;
    canvas.save();
    canvas.scale(s, s);
    Paint fill(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    switch (level) {
      case 2: // Keffiyeh scarf
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(5, 6, 23, 12),
            const Radius.circular(3),
          ),
          fill(const Color(0xFF0E7A5F)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(13, 11, 19, 23),
            const Radius.circular(2.5),
          ),
          fill(const Color(0xFF149E7B)),
        );
      case 3: // Green headband
        canvas.drawArc(
          const Rect.fromLTRB(3, 10, 25, 22),
          math.pi,
          math.pi,
          false,
          stroke(const Color(0xFF149E7B), 5),
        );
        canvas.drawCircle(const Offset(14, 10), 2.5, fill(Colors.white));
      case 4: // Gold medal
        canvas.drawLine(
          const Offset(9, 3),
          const Offset(14, 11),
          stroke(const Color(0xFF0E7A5F), 3),
        );
        canvas.drawLine(
          const Offset(19, 3),
          const Offset(14, 11),
          stroke(const Color(0xFF0E7A5F), 3),
        );
        canvas.drawCircle(
          const Offset(14, 17),
          7,
          fill(const Color(0xFFF5B727)),
        );
        canvas.drawCircle(
          const Offset(14, 17),
          3.8,
          fill(const Color(0xFFFFE082)),
        );
      case 5: // Red cape
        final p = Path()
          ..moveTo(9, 6)
          ..lineTo(19, 6)
          ..lineTo(24, 23)
          ..lineTo(4, 23)
          ..close();
        canvas.drawPath(p, fill(const Color(0xFFD33F34)));
        canvas.drawLine(
          const Offset(14, 7),
          const Offset(14, 22),
          stroke(const Color(0xFFB71C1C), 1.6),
        );
      case 6: // Gold crown
        final c = Path()
          ..moveTo(5, 21)
          ..lineTo(5, 9)
          ..lineTo(10, 14)
          ..lineTo(14, 6)
          ..lineTo(18, 14)
          ..lineTo(23, 9)
          ..lineTo(23, 21)
          ..close();
        canvas.drawPath(c, fill(const Color(0xFFF5B727)));
        canvas.drawCircle(
          const Offset(14, 16),
          1.8,
          fill(const Color(0xFFFFF59D)),
        );
      default: // Paw print
        canvas.drawOval(
          const Rect.fromLTRB(9, 13, 19, 22),
          fill(const Color(0xFF0E7A5F)),
        );
        for (final o in const [
          Offset(8, 9),
          Offset(14, 7),
          Offset(20, 9),
        ]) {
          canvas.drawCircle(o, 2.3, fill(const Color(0xFF0E7A5F)));
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RewardItemPainter oldDelegate) =>
      oldDelegate.level != level;
}

class _AtmospherePainter extends CustomPainter {
  _AtmospherePainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final leaf = Paint()
      ..color = (isDark ? const Color(0xFF1F6E56) : const Color(0xFF6BC9A3))
          .withValues(alpha: isDark ? 0.14 : 0.18)
      ..style = PaintingStyle.fill;
    // Soft organic leaf arcs on corners
    canvas.save();
    canvas.translate(-24, 34);
    canvas.rotate(0.45);
    canvas.drawOval(const Rect.fromLTWH(0, 0, 90, 40), leaf);
    canvas.restore();

    canvas.save();
    canvas.translate(size.width - 70, 12);
    canvas.rotate(-0.4);
    canvas.drawOval(const Rect.fromLTWH(0, 0, 100, 44), leaf);
    canvas.restore();

    // Gentle golden sparkles
    final star = Paint()
      ..color = const Color(0xFFF7C948).withValues(alpha: isDark ? 0.35 : 0.55)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final pt in [
      Offset(size.width * 0.15, 76),
      Offset(size.width * 0.85, 92),
      Offset(size.width * 0.24, 152),
    ]) {
      canvas.drawLine(
        Offset(pt.dx - 5, pt.dy),
        Offset(pt.dx + 5, pt.dy),
        star,
      );
      canvas.drawLine(
        Offset(pt.dx, pt.dy - 5),
        Offset(pt.dx, pt.dy + 5),
        star,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
