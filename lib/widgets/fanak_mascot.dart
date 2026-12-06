import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/shop.dart';

enum FanakMood { happy, cheer, sad, sleepy }

abstract final class FanakProgression {
  static const thresholds = [0, 100, 250, 500, 900, 1500];
  static const levelNames = [
    'فنك صغير',
    'فنك بالكوفية',
    'فنك رياضي',
    'فنك بطل',
    'فنك الفارس',
    'أمير الصحرا',
  ];
  static const unlocks = [
    'البداية',
    'كوفية',
    'رباط رأس أخضر',
    'ميدالية ذهبية',
    'عباءة حمراء',
    'تاج ذهبي',
  ];

  /// Growth stage names, one per level: cub up to full grown.
  static const stageNames = [
    'جرو صغير',
    'جرو كبير',
    'فتى',
    'شاب',
    'بالغ',
    'بالغ كامل',
  ];

  static String stageForLevel(int level) =>
      stageNames[(level - 1).clamp(0, stageNames.length - 1)];

  static const _stageSize = [0.72, 0.78, 0.84, 0.90, 0.95, 1.0];

  /// Size factor 0.72..1.0. Level sets the stage. Days of use add growth
  /// inside the stage (60 days fill 60% of the way to the next stage), and
  /// never reach the next stage by days alone.
  static double growth(int level, int days) {
    final i = (level - 1).clamp(0, _stageSize.length - 1);
    final base = _stageSize[i];
    if (i >= _stageSize.length - 1) return base;
    final frac = (days / 60.0).clamp(0.0, 1.0);
    return base + (_stageSize[i + 1] - base) * 0.6 * frac;
  }

  static int levelOf(int points) {
    var level = 1;
    for (var i = 1; i < thresholds.length; i++) {
      if (points >= thresholds[i]) level = i + 1;
    }
    return level;
  }

  static String titleForLevel(int level) =>
      levelNames[(level - 1).clamp(0, levelNames.length - 1)];

  static String unlockForLevel(int level) =>
      unlocks[(level - 1).clamp(0, unlocks.length - 1)];

  static double progressToNext(int points) {
    final level = levelOf(points);
    if (level >= thresholds.length) return 1.0;
    final start = thresholds[level - 1];
    final end = thresholds[level];
    return ((points - start) / (end - start)).clamp(0.0, 1.0);
  }

  static int? pointsToNext(int points) {
    final level = levelOf(points);
    if (level >= thresholds.length) return null;
    return math.max(0, thresholds[level] - points);
  }

  static FanakMood inferMood({
    required int completedToday,
    required int totalHabits,
    DateTime? now,
  }) {
    final time = now ?? DateTime.now();
    if (completedToday >= totalHabits && totalHabits > 0)
      return FanakMood.cheer;
    if (time.hour >= 23 || time.hour < 5) return FanakMood.sleepy;
    return FanakMood.happy;
  }

  static String quote(FanakMood mood, int seed) {
    const quotes = {
      FanakMood.happy: [
        'يا هلا يا بطل، جاهز لإنجاز اليوم؟',
        'أنا معك خطوة بخطوة، كمّل على راحتك.',
        'كل عادة صغيرة بتصنع فرق كبير.',
      ],
      FanakMood.cheer: [
        'ما شاء الله عليك! يوم مثالي بكل المقاييس!',
        'يا سلام! نقطة وراها نقطة نحو القمة!',
        'فخور فيك يا بطل، استمر بهالهمّة!',
      ],
      FanakMood.sad: [
        'ما تزعل، بنبدأ من جديد اليوم بقوة.',
        'السلسلة بتنبني تاني، أنا جنبك.',
        'يوم جديد وفرصة جديدة للأفضل.',
      ],
      FanakMood.sleepy: [
        'تأخرت السهرة، تصبح على خير وراحة.',
        'عيوني نعسانة... نام بكير بتصحى نشيط.',
        'الراحة جزء من الإنجاز، ريّح حالك.',
      ],
    };
    final list = quotes[mood]!;
    return list[seed.abs() % list.length];
  }
}

/// Which unlocked items Fanak wears. Item k is the item unlocked at level k
/// (2 keffiyeh, 3 headband, 4 medal, 5 cape, 6 crown). By default he wears
/// everything he has unlocked; the wardrobe lets the user take items off.
class FanakOutfit extends ChangeNotifier {
  FanakOutfit._();
  static final FanakOutfit instance = FanakOutfit._();
  static const _key = 'fanak_outfit_off';
  static const items = [2, 3, 4, 5, 6];

  final Set<int> _off = {};

  bool isOn(int item) => !_off.contains(item);

  /// Items that are visible at [level].
  Set<int> worn(int level) => {
    for (final i in items)
      if (i <= level && !_off.contains(i)) i,
  };

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _off
        ..clear()
        ..addAll((prefs.getStringList(_key) ?? const []).map(int.parse));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> toggle(int item) async {
    if (!_off.remove(item)) _off.add(item);
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setStringList(
        _key,
        _off.map((e) => '$e').toList(),
      );
    } catch (_) {}
  }
}

/// Days the app has been opened, used for the slow growth of the fox.
/// Stored locally only: a count and the last counted day.
class FanakGrowth extends ChangeNotifier {
  FanakGrowth._();
  static final FanakGrowth instance = FanakGrowth._();
  static const _countKey = 'fanak_days_count';
  static const _lastKey = 'fanak_last_day';

  int days = 0;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      days = prefs.getInt(_countKey) ?? 0;
      final now = DateTime.now();
      final today =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      if (prefs.getString(_lastKey) != today) {
        days += 1;
        await prefs.setInt(_countKey, days);
        await prefs.setString(_lastKey, today);
      }
      notifyListeners();
    } catch (_) {}
  }
}

/// Pure vector Fanak fennec fox rendered on a 200x200 coordinate space.
class FanakMascot extends StatefulWidget {
  const FanakMascot({
    super.key,
    this.points = 0,
    this.mood = FanakMood.happy,
    this.size = 76,
    this.animate = true,
    this.useOutfit = true,
  });

  /// When true the wardrobe choices decide which unlocked items are drawn.
  final bool useOutfit;
  final int points;
  final FanakMood mood;
  final double size;
  final bool animate;

  @override
  State<FanakMascot> createState() => _FanakMascotState();
}

class _FanakMascotState extends State<FanakMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.animate) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant FanakMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.useOutfit) {
      return ListenableBuilder(
        listenable: FanakGrowth.instance,
        builder: (context, _) => _paint(context, null),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        FanakOutfit.instance,
        FanakGrowth.instance,
      ]),
      builder: (context, _) => _paint(
        context,
        FanakOutfit.instance.worn(FanakProgression.levelOf(widget.points)),
      ),
    );
  }

  Widget _paint(BuildContext context, Set<int>? outfit) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final level = FanakProgression.levelOf(widget.points);
    final growth = FanakProgression.growth(level, FanakGrowth.instance.days);
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: reduceMotion || !widget.animate
            ? CustomPaint(
                painter: _FanakPainter(
                  mood: widget.mood,
                  level: level,
                  growth: growth,
                  outfit: outfit,
                  shopWorn: widget.useOutfit
                      ? ShopStore.instance.wornPainterIds
                      : null,
                  breath: 0.5,
                ),
              )
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final eased = Curves.easeInOut.transform(_controller.value);
                  return Transform.translate(
                    offset: Offset(0, -1.8 * eased),
                    child: CustomPaint(
                      painter: _FanakPainter(
                        mood: widget.mood,
                        level: level,
                        growth: growth,
                        outfit: outfit,
                        shopWorn: widget.useOutfit
                            ? ShopStore.instance.wornPainterIds
                            : null,
                        breath: eased,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _FanakPainter extends CustomPainter {
  _FanakPainter({
    required this.mood,
    required this.level,
    required this.breath,
    this.growth = 1.0,
    this.outfit,
    this.shopWorn,
  });

  final FanakMood mood;
  final int level;
  final double breath;
  final double growth;
  final Set<int>? outfit;

  /// Shop-bought accessory painter ids (10-14) currently worn.
  final Set<int>? shopWorn;

  bool shows(int item) =>
      level >= item && (outfit == null || outfit!.contains(item));

  bool shopShows(int id) => shopWorn?.contains(id) ?? false;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 200.0;
    canvas.save();
    canvas.translate((size.width - 200 * s) / 2, (size.height - 200 * s) / 2);
    canvas.scale(s, s);
    // Growth: scale about the feet so the fox stays on the ground.
    canvas.translate(100, 196);
    canvas.scale(growth);
    canvas.translate(-100, -196);
    // A cub has a smaller body under a relatively bigger head.
    final bodyK = 0.8 + 0.2 * ((growth - 0.72) / 0.28).clamp(0.0, 1.0);
    final headDy = (1 - bodyK) * 60;

    const orange = Color(0xFFE88C3C);
    const orangeDark = Color(0xFFC46422);
    const cream = Color(0xFFFDEBD0);
    const pink = Color(0xFFF0AAA0);
    const eye = Color(0xFF281E1E);
    const gold = Color(0xFFF0BE28);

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

    Path poly(List<double> v) {
      final p = Path()..moveTo(v[0], v[1]);
      for (var i = 2; i < v.length; i += 2) {
        p.lineTo(v[i], v[i + 1]);
      }
      return p..close();
    }

    canvas.save();
    canvas.translate(100, 196);
    canvas.scale(bodyK);
    canvas.translate(-100, -196);

    // Shop backpack behind body
    if (shopShows(14)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(50, 118, 84, 178),
          const Radius.circular(12),
        ),
        fill(const Color(0xFF3D5A80)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(56, 128, 84, 150),
          const Radius.circular(8),
        ),
        fill(const Color(0xFF98C1D9)),
      );
    }

    // Level 5+ cape behind body
    if (shows(5)) {
      canvas.drawPath(
        poly([72, 118, 128, 118, 150, 188, 50, 188]),
        fill(const Color(0xFFBE3C32)),
      );
    }

    // Tail
    canvas.save();
    canvas.translate(158, 142);
    canvas.rotate(0.06 * (breath - 0.5));
    canvas.translate(-158, -142);
    canvas.drawOval(const Rect.fromLTRB(128, 112, 192, 172), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(168, 140, 194, 170), fill(cream));
    canvas.restore();

    // Body & paws
    canvas.drawOval(const Rect.fromLTRB(65, 112, 135, 192), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(80, 128, 120, 186), fill(cream));
    canvas.drawOval(const Rect.fromLTRB(70, 180, 96, 196), fill(orangeDark));
    canvas.drawOval(const Rect.fromLTRB(104, 180, 130, 196), fill(orangeDark));

    canvas.restore();
    canvas.save();
    canvas.translate(0, headDy);

    // Ears
    canvas.drawPath(poly([48, 74, 58, 6, 96, 52]), fill(orange));
    canvas.drawPath(poly([152, 74, 142, 6, 104, 52]), fill(orange));
    canvas.drawPath(poly([58, 62, 62, 24, 84, 54]), fill(pink));
    canvas.drawPath(poly([142, 62, 138, 24, 116, 54]), fill(pink));

    // Head & cheeks
    canvas.drawOval(const Rect.fromLTRB(35, 40, 165, 136), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(55, 84, 145, 136), fill(cream));

    // Level 3+ headband
    if (shows(3)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(46, 50, 154, 62),
          const Radius.circular(6),
        ),
        fill(const Color(0xFF0E7A5F)),
      );
      canvas.drawCircle(const Offset(100, 56), 4, fill(Colors.white));
    }

    // Level 6 crown
    if (shows(6)) {
      canvas.drawPath(
        poly([78, 46, 78, 20, 90, 33, 100, 14, 110, 33, 122, 20, 122, 46]),
        fill(gold),
      );
    }

    // Shop cap over the head top
    if (shopShows(11)) {
      canvas.drawArc(
        const Rect.fromLTRB(58, 26, 142, 84),
        math.pi,
        math.pi,
        true,
        fill(const Color(0xFFD84343)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(102, 56, 158, 68),
          const Radius.circular(6),
        ),
        fill(const Color(0xFFB23232)),
      );
    }

    // Shop headphones
    if (shopShows(13)) {
      canvas.drawArc(
        const Rect.fromLTRB(52, 30, 148, 96),
        math.pi * 1.05,
        math.pi * 0.9,
        false,
        stroke(const Color(0xFF37474F), 7),
      );
      for (final x in const [50.0, 150.0]) {
        canvas.drawCircle(Offset(x, 84), 11, fill(const Color(0xFF37474F)));
        canvas.drawCircle(Offset(x, 84), 6, fill(const Color(0xFF78909C)));
      }
    }

    // Eyes
    final eyePaint = fill(eye);
    final eyeStroke = stroke(eye, 4);
    for (final x in const [72.0, 128.0]) {
      if (mood == FanakMood.cheer) {
        canvas.drawArc(
          Rect.fromLTRB(x - 11, 76, x + 11, 96),
          math.pi * 1.11,
          math.pi * 0.78,
          false,
          eyeStroke,
        );
      } else if (mood == FanakMood.sleepy) {
        canvas.drawArc(
          Rect.fromLTRB(x - 11, 74, x + 11, 94),
          math.pi * 0.11,
          math.pi * 0.78,
          false,
          eyeStroke,
        );
      } else {
        canvas.drawCircle(
          Offset(x, 82),
          mood == FanakMood.sad ? 8 : 9,
          eyePaint,
        );
        canvas.drawCircle(Offset(x + 3, 79), 3, fill(Colors.white));
      }
    }

    if (mood == FanakMood.sad) {
      canvas.drawLine(const Offset(58, 74), const Offset(84, 66), eyeStroke);
      canvas.drawLine(const Offset(142, 74), const Offset(116, 66), eyeStroke);
      canvas.drawOval(
        const Rect.fromLTRB(64, 92, 72, 104),
        fill(const Color(0xFF78BEEB)),
      );
    }

    // Shop scarf at the neck
    if (shopShows(12)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(60, 126, 140, 144),
          const Radius.circular(8),
        ),
        fill(const Color(0xFF0E7A5F)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(108, 140, 128, 168),
          const Radius.circular(6),
        ),
        fill(const Color(0xFF0B664F)),
      );
    }

    // Shop sunglasses over the eyes
    if (shopShows(10)) {
      final lens = fill(const Color(0xFF212121));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(58, 72, 88, 94),
          const Radius.circular(8),
        ),
        lens,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(112, 72, 142, 94),
          const Radius.circular(8),
        ),
        lens,
      );
      canvas.drawLine(
        const Offset(88, 78),
        const Offset(112, 78),
        stroke(const Color(0xFF212121), 4),
      );
    }

    // Nose
    canvas.drawOval(const Rect.fromLTRB(94, 96, 106, 104), eyePaint);

    // Mouth
    final mouthStroke = stroke(eye, 3.5);
    switch (mood) {
      case FanakMood.happy:
        canvas.drawArc(
          const Rect.fromLTRB(88, 100, 112, 120),
          math.pi * 0.11,
          math.pi * 0.78,
          false,
          mouthStroke,
        );
      case FanakMood.cheer:
        canvas.drawArc(
          const Rect.fromLTRB(84, 102, 116, 130),
          0,
          math.pi,
          true,
          fill(const Color(0xFFAA3232)),
        );
        canvas.drawOval(const Rect.fromLTRB(93, 116, 107, 127), fill(pink));
      case FanakMood.sad:
        canvas.drawArc(
          const Rect.fromLTRB(88, 112, 112, 128),
          math.pi * 1.11,
          math.pi * 0.78,
          false,
          mouthStroke,
        );
      case FanakMood.sleepy:
        canvas.drawOval(const Rect.fromLTRB(96, 108, 104, 116), stroke(eye, 3));
    }

    // Level 2+ keffiyeh
    if (shows(2)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(60, 128, 140, 148),
          const Radius.circular(9),
        ),
        fill(Colors.white),
      );
      final checkPaint = fill(const Color(0xFF141414));
      for (var i = 0; i < 8; i++) {
        for (var j = 0; j < 2; j++) {
          if ((i + j).isEven) {
            canvas.drawRect(
              Rect.fromLTWH(64 + i * 9.5, 131 + j * 8.0, 6, 6),
              checkPaint,
            );
          }
        }
      }
      canvas.drawPath(
        poly([112, 144, 132, 144, 138, 172, 118, 168]),
        fill(Colors.white),
      );
      canvas.drawLine(
        const Offset(116, 152),
        const Offset(132, 154),
        stroke(const Color(0xFF141414), 3),
      );
      canvas.drawLine(
        const Offset(118, 162),
        const Offset(134, 164),
        stroke(const Color(0xFF141414), 3),
      );
    }

    // Level 4+ medal
    if (shows(4)) {
      final ribbon = stroke(const Color(0xFFBE3C32), 4);
      canvas.drawLine(const Offset(92, 148), const Offset(100, 162), ribbon);
      canvas.drawLine(const Offset(108, 148), const Offset(100, 162), ribbon);
      canvas.drawCircle(const Offset(100, 168), 10, fill(gold));
      canvas.drawCircle(
        const Offset(100, 168),
        5,
        fill(const Color(0xFFFFE178)),
      );
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FanakPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.level != level ||
      oldDelegate.growth != growth ||
      !_sameSet(oldDelegate.outfit, outfit) ||
      oldDelegate.breath != breath;
}

bool _sameSet(Set<int>? a, Set<int>? b) =>
    a == b ||
    (a != null && b != null && a.length == b.length && a.containsAll(b));
