import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// How a game round ended.
enum GameOutcome { win, loss, draw }

/// Per-game visual identity for the result screen. Every game gets its own
/// celebration in the fancy direction the user picked: Fanak celebration for
/// mascot-flavored games, trophy and champion-night styles elsewhere.
enum ResultTheme { fox, trophy, champion, party }

class _ThemeData {
  const _ThemeData({
    required this.winGradient,
    required this.border,
    required this.hero,
    required this.heroAccessory,
    required this.glow,
    required this.button,
    required this.buttonText,
    this.heroImage,
    this.ribbonImage,
    this.starImage,
    this.coinsImage,
  });

  final List<Color> winGradient;
  final Color border;
  final String hero;
  final String? heroAccessory;
  final Color glow;
  final Color button;
  final Color buttonText;

  /// Exact-art assets (cut from the approved mockup). When set, they replace
  /// the emoji approximations: crown hero, title ribbon, filled star, coins.
  final String? heroImage;
  final String? ribbonImage;
  final String? starImage;
  final String? coinsImage;
}

const _themes = <ResultTheme, _ThemeData>{
  ResultTheme.fox: _ThemeData(
    winGradient: [Color(0xFF4AA3DF), Color(0xFFBDE7FB)],
    border: Colors.white,
    hero: '🦊',
    heroAccessory: '🏅',
    glow: Color(0xFFFFF3C4),
    button: Color(0xFF43A047),
    buttonText: Colors.white,
  ),
  ResultTheme.trophy: _ThemeData(
    winGradient: [Color(0xFF0E5C40), Color(0xFF1E8A5F)],
    border: Color(0xFFFFD54A),
    hero: '🏆',
    heroAccessory: '✨',
    glow: Color(0xFFFFE082),
    button: Color(0xFFF3B73F),
    buttonText: Color(0xFF3E2C00),
  ),
  ResultTheme.champion: _ThemeData(
    winGradient: [Color(0xFF1D1240), Color(0xFF0E0A22)],
    border: Color(0xFFE8BC55),
    hero: '👑',
    heroAccessory: '🎆',
    glow: Color(0xFFFFE082),
    button: Color(0xFFF3B73F),
    buttonText: Color(0xFF2C1E00),
    heroImage: 'assets/images/champion_crown.png',
    ribbonImage: 'assets/images/champion_ribbon.png',
    starImage: 'assets/images/champion_star.png',
    coinsImage: 'assets/images/champion_coins.png',
  ),
  ResultTheme.party: _ThemeData(
    winGradient: [Color(0xFFEF5DA8), Color(0xFFB983FF)],
    border: Colors.white,
    hero: '🎉',
    heroAccessory: '🎈',
    glow: Color(0xFFFFD1E8),
    button: Color(0xFF2FA36B),
    buttonText: Colors.white,
  ),
};

/// A proper result screen for every game: celebration on win (three stars,
/// confetti, the points reward shown big), a fair shake on loss and draw,
/// themed per game.
Future<void> showGameResult(
  BuildContext context, {
  required GameOutcome outcome,
  required int stars,
  required int points,
  required ResultTheme theme,
  VoidCallback? onRematch,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'result',
    barrierColor: Colors.black.withValues(alpha: 0.72),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, _, _) => BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Center(
        child: _GameResultCard(
          outcome: outcome,
          stars: stars,
          points: points,
          theme: theme,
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
    required this.theme,
    this.onRematch,
  });

  final GameOutcome outcome;
  final int stars;
  final int points;
  final ResultTheme theme;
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
    final theme = _themes[widget.theme]!;
    final title = won
        ? 'مبروك الفوز!'
        : draw
        ? 'تعادل!'
        : 'خسرت هالجولة';
    final hasArt = theme.heroImage != null;
    final gradient = won
        ? theme.winGradient
        : [
            Color.lerp(theme.winGradient[0], const Color(0xFF8A97A5), 0.6)!,
            Color.lerp(theme.winGradient[1], const Color(0xFFC3CDD6), 0.6)!,
          ];
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const Key('game_result_dialog'),
        width: 340,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              margin: EdgeInsets.only(top: hasArt ? 66 : 40),
              padding: EdgeInsets.fromLTRB(20, hasArt ? 64 : 52, 20, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: gradient,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: won ? theme.border : Colors.white70,
                  width: 3,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 22,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasArt)
                    const SizedBox.shrink()
                  else
                    Text(
                      title,
                      key: const Key('game_result_title'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black38, blurRadius: 4)],
                    ),
                  ),
                  const SizedBox(height: 12),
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
                                horizontal: 5,
                              ),
                              child: i < widget.stars && theme.starImage != null
                                  ? Image.asset(
                                      theme.starImage!,
                                      width: 52,
                                      height: 62,
                                      fit: BoxFit.contain,
                                    )
                                  : Text(
                                      i < widget.stars ? '⭐' : '☆',
                                style: TextStyle(
                                  fontSize: 44,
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
                  const SizedBox(height: 12),
                  if (widget.points > 0 && theme.coinsImage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Image.asset(
                        theme.coinsImage!,
                        key: const Key('game_result_coins'),
                        width: 110,
                        fit: BoxFit.contain,
                      ),
                    ),
                  if (widget.points > 0)
                    Container(
                      key: const Key('game_result_points'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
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
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '+${widget.points} نقطة 🪙',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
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
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (widget.onRematch != null)
                        FilledButton(
                          key: const Key('game_result_rematch'),
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.button,
                            foregroundColor: theme.buttonText,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 12,
                            ),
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
            // Themed hero badge with a soft glow, bouncing in. Exact-art
            // themes (champion) use the approved mockup artwork.
            TweenAnimationBuilder<double>(
              key: const Key('game_result_hero'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (context, t, _) => Transform.scale(
                scale: t,
                child: Opacity(
                  opacity: won ? 1 : 0.65,
                  child: hasArt
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              theme.heroImage!,
                              width: 150,
                              fit: BoxFit.contain,
                            ),
                            Transform.translate(
                              offset: const Offset(0, -14),
                              child: won && theme.ribbonImage != null
                                  ? Image.asset(
                                      theme.ribbonImage!,
                                      key: const Key('game_result_title_image'),
                                      width: 220,
                                      fit: BoxFit.contain,
                                    )
                                  : Text(
                                      title,
                                      key: const Key('game_result_title'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black38,
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ],
                        )
                      : Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                theme.glow,
                                theme.glow.withValues(alpha: 0),
                              ],
                            ),
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Text(
                                theme.hero,
                                style: const TextStyle(fontSize: 58),
                              ),
                              if (theme.heroAccessory != null)
                                Positioned(
                                  left: -2,
                                  bottom: -2,
                                  child: Text(
                                    theme.heroAccessory!,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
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
