import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// How a game round ended.
enum GameOutcome { win, loss, draw }

/// A proper result screen for every game: celebration on win (three stars,
/// confetti, the points reward shown big), a fair shake on loss and draw.
Future<void> showGameResult(
  BuildContext context, {
  required GameOutcome outcome,
  required int stars,
  required int points,
  required String gameEmoji,
  VoidCallback? onRematch,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'result',
    barrierColor: Colors.black.withValues(alpha: 0.72),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) => BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Center(
        child: _GameResultCard(
          outcome: outcome,
          stars: stars,
          points: points,
          gameEmoji: gameEmoji,
          onRematch: onRematch,
        ),
      ),
    ),
    transitionBuilder: (context, anim, _, child) => ScaleTransition(
      scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _GameResultCard extends StatefulWidget {
  const _GameResultCard({
    required this.outcome,
    required this.stars,
    required this.points,
    required this.gameEmoji,
    this.onRematch,
  });

  final GameOutcome outcome;
  final int stars;
  final int points;
  final String gameEmoji;
  final VoidCallback? onRematch;

  @override
  State<_GameResultCard> createState() => _GameResultCardState();
}

class _GameResultCardState extends State<_GameResultCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final won = widget.outcome == GameOutcome.win;
    final draw = widget.outcome == GameOutcome.draw;
    final title = won
        ? 'مبروك الفوز!'
        : draw
        ? 'تعادل!'
        : 'خسرت هالجولة';
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const Key('game_result_dialog'),
        width: 320,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 34),
              padding: const EdgeInsets.fromLTRB(20, 44, 20, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: won
                      ? const [Color(0xFF4AA3DF), Color(0xFF9FD8F6)]
                      : const [Color(0xFF8FA3B8), Color(0xFFC7D5E0)],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    key: const Key('game_result_title'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 3)],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        TweenAnimationBuilder<double>(
                          key: Key('game_result_star_$i'),
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 350 + i * 220),
                          curve: Curves.easeOutBack,
                          builder: (context, t, _) => Transform.scale(
                            scale: t,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                i < widget.stars ? '⭐' : '☆',
                                style: TextStyle(
                                  fontSize: 36,
                                  color: i < widget.stars
                                      ? const Color(0xFFFFC93C)
                                      : Colors.white70,
                                  shadows: const [
                                    Shadow(color: Colors.black26, blurRadius: 2),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (widget.points > 0)
                    Container(
                      key: const Key('game_result_points'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: const RadialGradient(
                          center: Alignment(-0.35, -0.4),
                          radius: 1.0,
                          colors: [
                            Color(0xFFFFE9B8),
                            Color(0xFFFFC93C),
                            Color(0xFFFF9F45),
                          ],
                          stops: [0.0, 0.45, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '+${widget.points} نقطة 🪙',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black26, blurRadius: 2)],
                        ),
                      ),
                    )
                  else
                    const Text(
                      'جرّب مرة ثانية، بتقدر!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (widget.onRematch != null)
                        FilledButton(
                          key: const Key('game_result_rematch'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF4CAF50),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onRematch!();
                          },
                          child: const Text(
                            'العب مرة ثانية',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      const SizedBox(width: 10),
                      TextButton(
                        key: const Key('game_result_close'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'تم',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (won)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _confetti,
                    builder: (context, _) => CustomPaint(
                      painter: _ConfettiPainter(_confetti.value),
                    ),
                  ),
                ),
              ),
            Text(widget.gameEmoji, style: const TextStyle(fontSize: 56)),
          ],
        ),
      ),
    );
  }
}

/// One-shot falling confetti burst (bounded, no infinite animation).
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static const _colors = [
    Color(0xFFFF6B6B),
    Color(0xFFFFC93C),
    Color(0xFF6BCB77),
    Color(0xFF4D96FF),
    Color(0xFFB983FF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    for (var i = 0; i < 36; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = 0.5 + rnd.nextDouble();
      final y = -20 + t * speed * (size.height + 60);
      final w = 5 + rnd.nextDouble() * 6;
      final paint = Paint()..color = _colors[i % _colors.length];
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 6 * (rnd.nextBool() ? 1 : -1));
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.6),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
