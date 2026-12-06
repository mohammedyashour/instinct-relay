import 'dart:async';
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
    this.sky = false,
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

  /// Sky-card style (mockup #2): big celebrating fox, clouds, glossy stars.
  final bool sky;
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
    heroImage: 'assets/images/fox_celebrate.png',
    starImage: 'assets/images/fox_star.png',
    sky: true,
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
    with TickerProviderStateMixin {
  late final AnimationController _confetti;
  late final AnimationController _pulse;
  late final AnimationController _sweep;
  Timer? _sweepTimer;

  bool get _perfect => widget.stars >= 3 && widget.outcome == GameOutcome.win;

  @override
  void initState() {
    super.initState();
    _confetti = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    if (_perfect) {
      _pulse.repeat(reverse: true);
      _sweepTimer = Timer(const Duration(milliseconds: 1100), () {
        if (mounted) _sweep.forward();
      });
    }
  }

  @override
  void dispose() {
    _sweepTimer?.cancel();
    _confetti.dispose();
    _pulse.dispose();
    _sweep.dispose();
    super.dispose();
  }

  Widget _star(int i, _ThemeData theme) {
    final lit = i < widget.stars;
    final size = _perfect ? (i == 1 ? 76.0 : 64.0) : 56.0;
    Widget star;
    if (!lit) {
      star = SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.star_rounded,
              size: size,
              color: const Color(0xE6C9CCE8),
            ),
            Icon(
              Icons.star_rounded,
              size: size - 7,
              color: const Color(0xFF2A2F5A),
            ),
          ],
        ),
      );
    } else if (theme.starImage != null) {
      star = Image.asset(
        theme.starImage!,
        width: size,
        height: size * 1.1,
        fit: BoxFit.contain,
      );
    } else {
      star = SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.star_rounded,
              size: size,
              color: const Color(0xFFFFF3B0),
            ),
            ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFE066),
                  Color(0xFFFFB300),
                  Color(0xFFFF8F00),
                ],
              ).createShader(r),
              child: Icon(
                Icons.star_rounded,
                size: size - 5,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }
    if (lit) {
      star = DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFC107).withValues(alpha: 0.55),
              blurRadius: 18,
              spreadRadius: 2,
            ),
          ],
        ),
        child: star,
      );
    }
    final ms = lit ? 450 + i * 150 : 300 + i * 150;
    return TweenAnimationBuilder<double>(
      key: Key('game_result_star_$i'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: lit ? Curves.elasticOut : Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: lit ? 1 : t.clamp(0.0, 1.0),
        child: Transform.scale(scale: lit ? t : 0.8 + 0.2 * t, child: child),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: _perfect && i == 1 ? 16 : 0),
        child: star,
      ),
    );
  }

  Widget _starRow(_ThemeData theme) {
    final row = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            _star(i, theme),
          ],
        ],
      ),
    );
    return Semantics(
      label: 'حصلت على ${widget.stars} من 3 نجوم',
      child: SizedBox(
        height: 96,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (_perfect)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_pulse, _sweep]),
                    builder: (context, _) => CustomPaint(
                      key: const Key('game_result_perfect_fx'),
                      painter: _PerfectFxPainter(_pulse.value, _sweep.value),
                    ),
                  ),
                ),
              ),
            row,
          ],
        ),
      ),
    );
  }

  Widget _pointsPill() {
    return TweenAnimationBuilder<double>(
      key: const Key('game_result_points'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final n = (widget.points * t).round();
        final bounce = 1 + 0.07 * math.sin(t * math.pi);
        return Transform.scale(
          scale: bounce,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1F45),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFFFFC107), width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on_rounded,
                  size: 26,
                  color: Color(0xFFFFC107),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '\u2066+$n\u2069 عملة',
                      style: const TextStyle(
                        color: Color(0xFFFFE066),
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _skyStar(int i, _ThemeData theme) {
    final lit = i < widget.stars;
    final size = _perfect || widget.stars == 3 ? (i == 1 ? 84.0 : 68.0) : 62.0;
    Widget star = Image.asset(
      theme.starImage!,
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
    if (!lit) {
      star = Opacity(
        opacity: 0.7,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2,
            0.2,
            0.2,
            0,
            20,
            0.2,
            0.2,
            0.2,
            0,
            24,
            0.25,
            0.25,
            0.25,
            0,
            60,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: star,
        ),
      );
    }
    final ms = lit ? 450 + i * 150 : 300 + i * 150;
    return TweenAnimationBuilder<double>(
      key: Key('game_result_star_$i'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: lit ? Curves.elasticOut : Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: lit ? 1 : t.clamp(0.0, 1.0),
        child: Transform.scale(scale: lit ? t : 0.8 + 0.2 * t, child: child),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: i == 1 ? 14 : 0),
        child: star,
      ),
    );
  }

  Widget _skyPointsChip() {
    return TweenAnimationBuilder<double>(
      key: const Key('game_result_points'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final n = (widget.points * t).round();
        return Transform.scale(
          scale: 1 + 0.07 * math.sin(t * math.pi),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              height: 54,
              padding: const EdgeInsetsDirectional.only(end: 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(27),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFE27A), Color(0xFFFFB92E)],
                ),
                border: Border.all(color: const Color(0xFFFFE9A8), width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        center: Alignment(-0.3, -0.4),
                        colors: [Color(0xFFFFE066), Color(0xFFF59E0B)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFB7791F),
                        width: 3,
                      ),
                    ),
                    child: const Icon(
                      Icons.pets_rounded,
                      color: Color(0xFFB7791F),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      '\u2066+$n\u2069 عملة',
                      style: const TextStyle(
                        color: Color(0xFF4A2C00),
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSky(bool won, bool draw, _ThemeData theme) {
    final title = won
        ? 'مبروك الفوز!'
        : draw
        ? 'تعادل!'
        : 'خسرت هالجولة';
    final colors = won
        ? const [Color(0xFF4FB3F6), Color(0xFFBDE8FA), Color(0xFFEAF8FF)]
        : [
            Color.lerp(const Color(0xFF4FB3F6), const Color(0xFF8A97A5), 0.6)!,
            Color.lerp(const Color(0xFFBDE8FA), const Color(0xFFC3CDD6), 0.6)!,
            const Color(0xFFE4EAF0),
          ];
    const navy = Color(0xFF0D3B8E);
    return Material(
      color: Colors.transparent,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          key: const Key('game_result_dialog'),
          width: 340,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 104),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors,
                  ),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 22,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(27),
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: _SkyPainter()),
                        ),
                      ),
                      if (won)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _confetti,
                              builder: (context, _) => CustomPaint(
                                painter: _ConfettiPainter(_confetti.value, 44),
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 112, 22, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              key: const Key('game_result_title'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: navy,
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                                shadows: [
                                  Shadow(color: Colors.white, blurRadius: 8),
                                  Shadow(color: Colors.white, blurRadius: 3),
                                  Shadow(
                                    color: Colors.white,
                                    offset: Offset(1.5, 1.5),
                                  ),
                                  Shadow(
                                    color: Colors.white,
                                    offset: Offset(-1.5, -1.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Semantics(
                              label: 'حصلت على ${widget.stars} من 3 نجوم',
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      for (var i = 0; i < 3; i++) ...[
                                        if (i > 0) const SizedBox(width: 6),
                                        _skyStar(i, theme),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (widget.points > 0)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _skyPointsChip(),
                              )
                            else
                              const Text(
                                'جرّب مرة ثانية، بتقدر!',
                                style: TextStyle(
                                  color: navy,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            const SizedBox(height: 18),
                            if (widget.onRematch != null) ...[
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(28),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF6FD66F),
                                      Color(0xFF2E9E34),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFF1F7A2A),
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 6,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: TextButton.icon(
                                    key: const Key('game_result_rematch'),
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      widget.onRematch!();
                                    },
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      color: Colors.white,
                                      size: 26,
                                    ),
                                    label: const Text(
                                      'العب مرة ثانية',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: OutlinedButton(
                                key: const Key('game_result_close'),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFF5BB6F5),
                                    width: 2.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(28),
                                  ),
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text(
                                  'تم',
                                  style: TextStyle(
                                    color: navy,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                key: const Key('game_result_hero'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, t, child) => Transform.scale(
                  scale: t,
                  alignment: Alignment.bottomCenter,
                  child: Opacity(opacity: won ? 1 : 0.7, child: child),
                ),
                child: Image.asset(
                  theme.heroImage!,
                  height: 196,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final won = widget.outcome == GameOutcome.win;
    final draw = widget.outcome == GameOutcome.draw;
    final theme = _themes[widget.theme]!;
    if (theme.sky) return _buildSky(won, draw, theme);
    final hasArt = theme.heroImage != null;
    final title = _perfect
        ? 'ممتاز! 3 نجوم'
        : won
        ? 'مبروك الفوز!'
        : draw
        ? 'تعادل!'
        : 'خسرت هالجولة';
    final gradient = won
        ? theme.winGradient
        : [
            Color.lerp(theme.winGradient[0], const Color(0xFF8A97A5), 0.6)!,
            Color.lerp(theme.winGradient[1], const Color(0xFFC3CDD6), 0.6)!,
          ];
    final titleText = Text(
      title,
      key: const Key('game_result_title'),
      style: TextStyle(
        color: _perfect ? const Color(0xFFFFE066) : Colors.white,
        fontSize: hasArt ? 24 : 26,
        fontWeight: FontWeight.w900,
        shadows: [
          Shadow(
            color: _perfect ? const Color(0xFFFFA000) : Colors.black38,
            blurRadius: _perfect ? 10 : 4,
          ),
        ],
      ),
    );
    final top = hasArt ? 66.0 : 40.0;
    final buttonStyleBase = const Size(double.infinity, 52);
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
              margin: EdgeInsets.only(top: top),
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Stack(
                  children: [
                    // Confetti lives behind every label and button.
                    if (won)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _confetti,
                            builder: (context, _) => CustomPaint(
                              painter: _ConfettiPainter(
                                _confetti.value,
                                _perfect ? 80 : 36,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 440),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          hasArt ? 64 : 52,
                          24,
                          24,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasArt && won && theme.ribbonImage != null)
                              const SizedBox(height: 0)
                            else if (hasArt)
                              const SizedBox(height: 0)
                            else
                              titleText,
                            if (hasArt && _perfect) titleText,
                            const SizedBox(height: 20),
                            _starRow(theme),
                            const SizedBox(height: 20),
                            if (widget.points > 0 && theme.coinsImage != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Image.asset(
                                  theme.coinsImage!,
                                  key: const Key('game_result_coins'),
                                  width: 96,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            if (widget.points > 0)
                              _pointsPill()
                            else
                              const Text(
                                'جرّب مرة ثانية، بتقدر!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            const SizedBox(height: 24),
                            if (widget.onRematch != null) ...[
                              FilledButton(
                                key: const Key('game_result_rematch'),
                                style: FilledButton.styleFrom(
                                  minimumSize: buttonStyleBase,
                                  backgroundColor: theme.button,
                                  foregroundColor: theme.buttonText,
                                ),
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  widget.onRematch!();
                                },
                                child: const Text(
                                  'العب مرة ثانية',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            OutlinedButton(
                              key: const Key('game_result_close'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: buttonStyleBase,
                                side: const BorderSide(
                                  color: Color(0xFFFFE066),
                                  width: 2,
                                ),
                                foregroundColor: const Color(0xFFFFE066),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text(
                                'تم',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
                                  : titleText,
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

/// Pulsing glow, twinkling sparkles and a one-shot light sweep behind and
/// across the 3-star row.
class _PerfectFxPainter extends CustomPainter {
  _PerfectFxPainter(this.pulse, this.sweep);

  final double pulse;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = 90 * (0.9 + 0.2 * pulse);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD54F).withValues(alpha: 0.45),
            const Color(0x00FFD54F),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final rnd = math.Random(11);
    for (var i = 0; i < 7; i++) {
      final dx = (rnd.nextDouble() - 0.5) * size.width * 0.95;
      final dy = (rnd.nextDouble() - 0.5) * size.height * 0.9;
      final phase = (pulse + i / 7) % 1.0;
      final a = math.sin(phase * math.pi);
      final len = 4 + rnd.nextDouble() * 3.5;
      final p = Paint()
        ..color = (i.isEven ? Colors.white : const Color(0xFFFFE066))
            .withValues(alpha: a.clamp(0.0, 1.0))
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final o = c + Offset(dx, dy);
      canvas.drawLine(o - Offset(len, 0), o + Offset(len, 0), p);
      canvas.drawLine(o - Offset(0, len), o + Offset(0, len), p);
    }
    if (sweep > 0 && sweep < 1) {
      final x = -40 + (size.width + 80) * sweep;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 26, 0)
        ..lineTo(x + 6, size.height)
        ..lineTo(x - 20, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: 0.3),
      );
    }
  }

  @override
  bool shouldRepaint(_PerfectFxPainter old) =>
      old.pulse != pulse || old.sweep != sweep;
}

/// One-shot falling confetti burst (bounded, no infinite animation).
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.count);

  final double t;
  final int count;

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
    for (var i = 0; i < count; i++) {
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
  bool shouldRepaint(_ConfettiPainter old) => old.t != t || old.count != count;
}

/// Sky card backdrop: sun rays behind the stars and soft clouds, like the
/// approved mockup #2.
class _SkyPainter extends CustomPainter {
  const _SkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.58);
    // Rays.
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < 14; i++) {
      final a0 = i * math.pi / 7;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(
          c.dx + math.cos(a0) * size.height,
          c.dy + math.sin(a0) * size.height,
        )
        ..lineTo(
          c.dx + math.cos(a0 + 0.12) * size.height,
          c.dy + math.sin(a0 + 0.12) * size.height,
        )
        ..close();
      canvas.drawPath(path, ray);
    }
    canvas.drawCircle(
      c,
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF6C0).withValues(alpha: 0.85),
            const Color(0x00FFF6C0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: size.width * 0.45)),
    );
    // Clouds.
    void cloud(double x, double y, double s) {
      final p = Paint()..color = Colors.white.withValues(alpha: 0.92);
      for (final o in const [
        Offset(0, 0),
        Offset(26, -12),
        Offset(52, 0),
        Offset(24, 8),
      ]) {
        canvas.drawCircle(Offset(x + o.dx * s, y + o.dy * s), 20 * s, p);
      }
    }

    cloud(-6, size.height * 0.34, 1.1);
    cloud(size.width - 54, size.height * 0.5, 1.2);
    cloud(-10, size.height * 0.78, 1.3);
    cloud(size.width - 70, size.height * 0.92, 1.3);
    cloud(size.width * 0.35, size.height * 1.0, 1.5);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => false;
}
