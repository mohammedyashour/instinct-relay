import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/dance_sounds.dart';
import '../services/fanak_wardrobe.dart';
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
    if (completedToday >= totalHabits && totalHabits > 0) {
      return FanakMood.cheer;
    }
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
    this.dance,
    this.costume,
    this.extraAccessories,
    this.overrideLevel,
    this.overrideOutfit,
    this.overrideShopWorn,
    this.forceGrowth,
    this.soundEffects = false,
  });

  /// When true the wardrobe choices decide which unlocked items are drawn.
  final bool useOutfit;
  final int points;
  final FanakMood mood;
  final double size;
  final bool animate;

  /// Optional preview overrides (when null, reads from FanakWardrobe when [useOutfit] is true).
  final FanakDance? dance;
  final FanakCostume? costume;
  final Set<String>? extraAccessories;
  final int? overrideLevel;
  final Set<int>? overrideOutfit;
  final Set<int>? overrideShopWorn;
  final double? forceGrowth;

  /// When true, picking an animated dance plays its short sound effect once
  /// (studio stage use; silent everywhere else).
  final bool soundEffects;

  @override
  State<FanakMascot> createState() => _FanakMascotState();
}

class _FanakMascotState extends State<FanakMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  FanakDance get _effectiveDance =>
      widget.dance ??
      (widget.useOutfit ? FanakWardrobe.instance.dance : FanakDance.idle);

  Duration _durationFor(FanakDance d) => switch (d) {
    FanakDance.idle => const Duration(milliseconds: 2800),
    FanakDance.happyBounce => const Duration(milliseconds: 1100),
    FanakDance.wave => const Duration(milliseconds: 1600),
    FanakDance.dabke => const Duration(milliseconds: 1300),
    FanakDance.groove => const Duration(milliseconds: 1500),
    FanakDance.victory => const Duration(milliseconds: 1400),
    FanakDance.spin => const Duration(milliseconds: 1450),
    FanakDance.backflip => const Duration(milliseconds: 1500),
  };

  FanakDance? _lastSoundDance;

  void _maybePlayDanceSound(FanakDance dance) {
    if (!widget.soundEffects || !widget.animate) return;
    if (dance == FanakDance.idle || dance == _lastSoundDance) return;
    _lastSoundDance = dance;
    DanceSounds.instance.playFor(dance.name);
  }

  void _syncController() {
    final dance = _effectiveDance;
    _maybePlayDanceSound(dance);
    final dur = _durationFor(dance);
    if (_controller.duration != dur) {
      _controller.duration = dur;
    }
    if (!widget.animate) {
      _controller.stop();
      return;
    }
    if (dance == FanakDance.idle) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      // Non-idle dances use full 0..1 loop for cyclic choreography.
      _controller.repeat(reverse: false);
    }
  }

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    FanakWardrobe.instance.load();
    _controller = AnimationController(
      vsync: this,
      duration: _durationFor(_effectiveDance),
    );
    _syncController();
  }

  @override
  void didUpdateWidget(covariant FanakMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.dance != widget.dance ||
        oldWidget.useOutfit != widget.useOutfit) {
      _syncController();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.useOutfit &&
        widget.dance == null &&
        widget.costume == null &&
        widget.extraAccessories == null &&
        widget.overrideOutfit == null) {
      return ListenableBuilder(
        listenable: FanakGrowth.instance,
        builder: (context, _) => _paint(context, null),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        FanakOutfit.instance,
        FanakGrowth.instance,
        FanakWardrobe.instance,
        ShopStore.instance,
      ]),
      builder: (context, _) {
        final level =
            widget.overrideLevel ?? FanakProgression.levelOf(widget.points);
        final outfit =
            widget.overrideOutfit ??
            (widget.useOutfit ? FanakOutfit.instance.worn(level) : null);
        return _paint(context, outfit);
      },
    );
  }

  Widget _paint(BuildContext context, Set<int>? outfit) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final level =
        widget.overrideLevel ?? FanakProgression.levelOf(widget.points);
    final growth =
        widget.forceGrowth ??
        FanakProgression.growth(level, FanakGrowth.instance.days);
    final dance = _effectiveDance;
    final costume =
        widget.costume ??
        (widget.useOutfit ? FanakWardrobe.instance.costume : FanakCostume.none);
    final extras =
        widget.extraAccessories ??
        (widget.useOutfit
            ? FanakWardrobe.instance.equippedAccessories
            : const <String>{});
    final shopWorn =
        widget.overrideShopWorn ??
        (widget.useOutfit ? ShopStore.instance.wornPainterIds : null);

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
                  shopWorn: shopWorn,
                  costume: costume,
                  extraAccessories: extras,
                  dance: dance,
                  breath: 0.5,
                  phase: 0.0,
                ),
              )
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final raw = _controller.value;
                  final eased = dance == FanakDance.idle
                      ? Curves.easeInOut.transform(raw)
                      : 0.5 - 0.5 * math.cos(raw * math.pi * 2);
                  final dy = dance == FanakDance.idle ? -1.8 * eased : 0.0;
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: CustomPaint(
                      painter: _FanakPainter(
                        mood: widget.mood,
                        level: level,
                        growth: growth,
                        outfit: outfit,
                        shopWorn: shopWorn,
                        costume: costume,
                        extraAccessories: extras,
                        dance: dance,
                        breath: eased,
                        phase: raw,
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
    this.phase = 0.0,
    this.growth = 1.0,
    this.outfit,
    this.shopWorn,
    this.costume = FanakCostume.none,
    this.extraAccessories = const {},
    this.dance = FanakDance.idle,
  });

  final FanakMood mood;
  final int level;
  final double breath;
  final double phase;
  final double growth;
  final Set<int>? outfit;

  /// Shop-bought accessory painter ids (10-14) currently worn.
  final Set<int>? shopWorn;
  final FanakCostume costume;
  final Set<String> extraAccessories;
  final FanakDance dance;

  bool shows(int item) =>
      level >= item && (outfit == null || outfit!.contains(item));

  bool shopShows(int id) => shopWorn?.contains(id) ?? false;

  bool hasExtra(String id) => extraAccessories.contains(id);

  bool get _hasHandheld =>
      hasExtra('lantern') ||
      hasExtra('coffee_cup') ||
      hasExtra('book') ||
      hasExtra('balloon') ||
      hasExtra('soccer_ball') ||
      hasExtra('camera') ||
      hasExtra('magic_wand') ||
      hasExtra('knight_sword');

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 200.0;
    canvas.save();
    canvas.translate((size.width - 200 * s) / 2, (size.height - 200 * s) / 2);
    canvas.scale(s, s);

    // Dance choreography transforms
    final t = phase * math.pi * 2;
    var danceDx = 0.0;
    var danceDy = 0.0;
    var danceRot = 0.0;
    var danceScaleX = 1.0;
    var danceScaleY = 1.0;
    var headTilt = 0.0;
    var earBounce = 0.0;
    var leftArmAngle = 0.0;
    var rightArmAngle = 0.0;
    var leftPawDy = 0.0;
    var rightPawDy = 0.0;

    switch (dance) {
      case FanakDance.idle:
        break;
      case FanakDance.happyBounce:
        final bounce = math.sin(t * 2).abs();
        danceDy = -16 * bounce;
        danceScaleY = 1.0 + 0.04 * math.cos(t * 4);
        danceScaleX = 1.0 - 0.03 * math.cos(t * 4);
        earBounce = 0.14 * math.sin(t * 2);
        leftArmAngle = -0.35 - 0.35 * bounce;
        rightArmAngle = 0.35 + 0.35 * bounce;
      case FanakDance.wave:
        headTilt = 0.06 * math.sin(t);
        rightArmAngle = -2.1 + 0.45 * math.sin(t * 3);
        leftArmAngle = 0.18;
        earBounce = 0.05 * math.sin(t * 2);
      case FanakDance.dabke:
        // Rhythmic side-to-side traditional stomp & shoulder bounce
        danceDx = 14 * math.sin(t);
        danceDy = -10 * math.sin(t * 2).abs();
        danceRot = 0.08 * math.sin(t);
        headTilt = -0.06 * math.sin(t);
        leftPawDy = math.max(0, -10 * math.sin(t * 2));
        rightPawDy = math.max(0, 10 * math.sin(t * 2));
        leftArmAngle = -0.9 + 0.25 * math.sin(t * 2);
        rightArmAngle = -0.9 - 0.25 * math.sin(t * 2);
        earBounce = 0.09 * math.sin(t * 2);
      case FanakDance.groove:
        danceDx = 8 * math.sin(t);
        danceDy = -5 * math.sin(t * 2).abs();
        headTilt = 0.14 * math.sin(t);
        leftArmAngle = -0.6 + 0.5 * math.sin(t);
        rightArmAngle = 0.6 + 0.5 * math.sin(t);
        earBounce = 0.1 * math.cos(t * 2);
      case FanakDance.victory:
        final jump = math.sin(t * 2).abs();
        danceDy = -12 * jump;
        leftArmAngle = -2.4 + 0.2 * math.sin(t * 4);
        rightArmAngle = 2.4 - 0.2 * math.sin(t * 4);
        earBounce = 0.12 * jump;
      case FanakDance.spin:
        final cosSpin = math.cos(t);
        danceScaleX = cosSpin.abs().clamp(0.18, 1.0);
        danceDy = -12 * math.sin(t).abs();
        leftArmAngle = -0.8;
        rightArmAngle = 0.8;
      case FanakDance.backflip:
        final arc = math.sin(t / 2).abs();
        danceDy = -28 * arc;
        danceRot = t;
        leftArmAngle = -1.6;
        rightArmAngle = 1.6;
    }

    // Background auras / rainbows behind the character
    _paintBackAuras(canvas, t);

    // Growth: scale about the feet so the fox stays on the ground.
    canvas.translate(100, 196);
    canvas.scale(growth);
    canvas.translate(-100, -196);

    // Apply overall dance transform centered at body center
    if (dance != FanakDance.idle) {
      canvas.translate(100 + danceDx, 128 + danceDy);
      canvas.rotate(danceRot);
      canvas.scale(danceScaleX, danceScaleY);
      canvas.translate(-100, -128);
    }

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
    final tailWag = dance == FanakDance.idle
        ? 0.06 * (breath - 0.5)
        : 0.22 * math.sin(t * 2);
    canvas.rotate(tailWag);
    canvas.translate(-158, -142);
    canvas.drawOval(const Rect.fromLTRB(128, 112, 192, 172), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(168, 140, 194, 170), fill(cream));
    canvas.restore();

    // Body & paws
    canvas.drawOval(const Rect.fromLTRB(65, 112, 135, 192), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(80, 128, 120, 186), fill(cream));

    // Full-body costume overlays
    _paintCostume(canvas, costume, fill, stroke, poly);

    // Paws (with optional dabke step offsets)
    canvas.drawOval(
      Rect.fromLTRB(70, 180 - leftPawDy, 96, 196 - leftPawDy),
      fill(orangeDark),
    );
    canvas.drawOval(
      Rect.fromLTRB(104, 180 - rightPawDy, 130, 196 - rightPawDy),
      fill(orangeDark),
    );

    // Animated arms & handheld props (only drawn when dancing, wearing costume, or holding prop so default golden stays exact)
    if (dance != FanakDance.idle ||
        costume != FanakCostume.none ||
        _hasHandheld) {
      _paintArmsAndProps(
        canvas,
        costume: costume,
        leftArmAngle: leftArmAngle,
        rightArmAngle: rightArmAngle,
        fill: fill,
        stroke: stroke,
        orange: orange,
        cream: cream,
      );
    }

    canvas.restore();
    canvas.save();
    canvas.translate(100, 106 + headDy);
    canvas.rotate(headTilt);
    canvas.translate(-100, -106);

    // Left & right ears (with subtle dance bounce)
    canvas.save();
    canvas.translate(68, 60);
    canvas.rotate(-earBounce);
    canvas.translate(-68, -60);
    canvas.drawPath(poly([48, 74, 58, 6, 96, 52]), fill(orange));
    canvas.drawPath(poly([58, 62, 62, 24, 84, 54]), fill(pink));
    canvas.restore();

    canvas.save();
    canvas.translate(132, 60);
    canvas.rotate(earBounce);
    canvas.translate(-132, -60);
    canvas.drawPath(poly([152, 74, 142, 6, 104, 52]), fill(orange));
    canvas.drawPath(poly([142, 62, 138, 24, 116, 54]), fill(pink));
    canvas.restore();

    // Head & cheeks
    canvas.drawOval(const Rect.fromLTRB(35, 40, 165, 136), fill(orange));
    canvas.drawOval(const Rect.fromLTRB(55, 84, 145, 136), fill(cream));

    // Ninja hood wrap on head when ninja costume is active
    if (costume == FanakCostume.ninja) {
      canvas.drawArc(
        const Rect.fromLTRB(36, 40, 164, 108),
        math.pi,
        math.pi,
        true,
        fill(const Color(0xFF263238)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(44, 52, 156, 63),
          const Radius.circular(5),
        ),
        fill(const Color(0xFFC62828)),
      );
    }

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

    // Extra headwear accessories
    _paintHeadwear(canvas, fill, stroke, poly);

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
      if (mood == FanakMood.cheer || dance == FanakDance.victory) {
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

    // Extra eyewear
    _paintEyewear(canvas, fill, stroke);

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

    // Foreground auras & companions
    _paintFrontAuras(canvas, t, fill, stroke);

    canvas.restore();
  }

  void _paintCostume(
    Canvas canvas,
    FanakCostume costume,
    Paint Function(Color) fill,
    Paint Function(Color, double) stroke,
    Path Function(List<double>) poly,
  ) {
    switch (costume) {
      case FanakCostume.none:
        return;
      case FanakCostume.hoodie:
        const hood = Color(0xFF0E6B53);
        const hoodDark = Color(0xFF074435);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(60, 118, 140, 178),
            const Radius.circular(18),
          ),
          fill(hood),
        );
        // Hood collar
        canvas.drawOval(
          const Rect.fromLTRB(70, 112, 130, 134),
          fill(hoodDark),
        );
        // Kangaroo pocket
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(80, 156, 120, 174),
            const Radius.circular(8),
          ),
          fill(hoodDark),
        );
        // Drawstrings
        canvas.drawLine(
          const Offset(89, 130),
          const Offset(87, 148),
          stroke(Colors.white, 2.8),
        );
        canvas.drawLine(
          const Offset(111, 130),
          const Offset(113, 148),
          stroke(Colors.white, 2.8),
        );
        // White "N" emblem like the 3D mascot
        canvas.drawLine(
          const Offset(94, 150),
          const Offset(94, 138),
          stroke(Colors.white, 2.5),
        );
        canvas.drawLine(
          const Offset(94, 138),
          const Offset(106, 150),
          stroke(Colors.white, 2.5),
        );
        canvas.drawLine(
          const Offset(106, 150),
          const Offset(106, 138),
          stroke(Colors.white, 2.5),
        );
      case FanakCostume.pajama:
        const pj = Color(0xFF3E4E88);
        const pjTrim = Color(0xFF8EA4E8);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(62, 118, 138, 180),
            const Radius.circular(18),
          ),
          fill(pj),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(78, 118, 122, 130),
            const Radius.circular(6),
          ),
          fill(pjTrim),
        );
        // Stars & crescent
        for (final pos in const [
          Offset(82, 145),
          Offset(118, 142),
          Offset(112, 166),
          Offset(84, 168),
        ]) {
          canvas.drawCircle(pos, 2.6, fill(const Color(0xFFFFD54F)));
        }
        canvas.drawCircle(
          const Offset(100, 150),
          8,
          fill(const Color(0xFFFFD54F)),
        );
        canvas.drawCircle(const Offset(103, 148), 6.5, fill(pj));
      case FanakCostume.sport:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(62, 118, 138, 178),
            const Radius.circular(16),
          ),
          fill(const Color(0xFF159A72)),
        );
        canvas.drawRect(
          const Rect.fromLTRB(64, 144, 136, 154),
          fill(Colors.white),
        );
        canvas.drawRect(
          const Rect.fromLTRB(64, 148, 136, 150),
          fill(const Color(0xFF0A523E)),
        );
        canvas.drawCircle(const Offset(100, 136), 6, fill(Colors.white));
        canvas.drawCircle(
          const Offset(100, 136),
          3.2,
          fill(const Color(0xFFF5B727)),
        );
      case FanakCostume.explorer:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(61, 118, 139, 179),
            const Radius.circular(16),
          ),
          fill(const Color(0xFFA67B44)),
        );
        canvas.drawRect(
          const Rect.fromLTRB(94, 120, 106, 178),
          fill(const Color(0xFFFDEBD0)),
        );
        // Pockets
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(70, 148, 88, 166),
            const Radius.circular(4),
          ),
          fill(const Color(0xFF835E30)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(112, 148, 130, 166),
            const Radius.circular(4),
          ),
          fill(const Color(0xFF835E30)),
        );
      case FanakCostume.thobe:
        // White thobe + dark bisht with gold embroidery
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(64, 118, 136, 184),
            const Radius.circular(16),
          ),
          fill(const Color(0xFFFAFAFA)),
        );
        canvas.drawPath(
          poly([62, 120, 92, 120, 90, 184, 56, 184]),
          fill(const Color(0xFF2B2118)),
        );
        canvas.drawPath(
          poly([108, 120, 138, 120, 144, 184, 110, 184]),
          fill(const Color(0xFF2B2118)),
        );
        canvas.drawLine(
          const Offset(91, 121),
          const Offset(90, 182),
          stroke(const Color(0xFFF0BE28), 3.2),
        );
        canvas.drawLine(
          const Offset(109, 121),
          const Offset(110, 182),
          stroke(const Color(0xFFF0BE28), 3.2),
        );
      case FanakCostume.knight:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(61, 118, 139, 178),
            const Radius.circular(16),
          ),
          fill(const Color(0xFFB0BEC5)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(70, 124, 130, 168),
            const Radius.circular(12),
          ),
          fill(const Color(0xFFCFD8DC)),
        );
        canvas.drawPath(
          poly([100, 132, 112, 142, 100, 162, 88, 142]),
          fill(const Color(0xFF1565C0)),
        );
        canvas.drawRect(
          const Rect.fromLTRB(62, 164, 138, 172),
          fill(const Color(0xFF5D4037)),
        );
        canvas.drawCircle(
          const Offset(100, 168),
          5,
          fill(const Color(0xFFF0BE28)),
        );
      case FanakCostume.ninja:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(62, 118, 138, 178),
            const Radius.circular(16),
          ),
          fill(const Color(0xFF263238)),
        );
        canvas.drawLine(
          const Offset(72, 122),
          const Offset(128, 164),
          stroke(const Color(0xFFC62828), 5),
        );
        canvas.drawRect(
          const Rect.fromLTRB(62, 162, 138, 170),
          fill(const Color(0xFFC62828)),
        );
      case FanakCostume.chef:
      case FanakCostume.construction:
      case FanakCostume.sailor:
      case FanakCostume.graduation:
        return; // 3D-only outfits: the 2D mascot keeps the original look
      case FanakCostume.astronaut:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(58, 116, 142, 180),
            const Radius.circular(18),
          ),
          fill(const Color(0xFFF1F5F9)),
        );
        // Helmet collar ring
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(70, 116, 130, 128),
            const Radius.circular(6),
          ),
          fill(const Color(0xFF2F80ED)),
        );
        // Chest control unit
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(84, 136, 116, 158),
            const Radius.circular(6),
          ),
          fill(const Color(0xFF334155)),
        );
        canvas.drawCircle(
          const Offset(93, 147),
          3.5,
          fill(const Color(0xFF38BDF8)),
        );
        canvas.drawCircle(
          const Offset(107, 147),
          3.5,
          fill(const Color(0xFFF43F5E)),
        );
    }
  }

  void _paintArmsAndProps(
    Canvas canvas, {
    required FanakCostume costume,
    required double leftArmAngle,
    required double rightArmAngle,
    required Paint Function(Color) fill,
    required Paint Function(Color, double) stroke,
    required Color orange,
    required Color cream,
  }) {
    final sleeveColor = switch (costume) {
      FanakCostume.hoodie => const Color(0xFF0E6B53),
      FanakCostume.pajama => const Color(0xFF3E4E88),
      FanakCostume.sport => const Color(0xFF159A72),
      FanakCostume.explorer => const Color(0xFFA67B44),
      FanakCostume.thobe => const Color(0xFF2B2118),
      FanakCostume.knight => const Color(0xFF90A4AE),
      FanakCostume.ninja => const Color(0xFF263238),
      FanakCostume.astronaut => const Color(0xFFF1F5F9),
      FanakCostume.chef ||
      FanakCostume.construction ||
      FanakCostume.sailor ||
      FanakCostume.graduation ||
      FanakCostume.none => orange,
    };

    // Left arm (viewer's left)
    canvas.save();
    canvas.translate(68, 134);
    canvas.rotate(leftArmAngle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-22, -7, 4, 9),
        const Radius.circular(8),
      ),
      fill(sleeveColor),
    );
    canvas.drawCircle(const Offset(-22, 1), 7.5, fill(orange));
    canvas.restore();

    // Right arm (viewer's right — also holds handheld props)
    canvas.save();
    canvas.translate(132, 134);
    canvas.rotate(rightArmAngle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-4, -7, 22, 9),
        const Radius.circular(8),
      ),
      fill(sleeveColor),
    );
    canvas.drawCircle(const Offset(22, 1), 7.5, fill(orange));

    // Handheld prop attached to right paw
    if (hasExtra('magic_wand')) {
      canvas.drawLine(
        const Offset(22, 2),
        const Offset(40, -24),
        stroke(const Color(0xFF6D4C41), 3.5),
      );
      canvas.drawCircle(
        const Offset(42, -27),
        8,
        fill(const Color(0xFFF5B727)),
      );
      canvas.drawCircle(
        const Offset(42, -27),
        4,
        fill(const Color(0xFFFFF59D)),
      );
    } else if (hasExtra('knight_sword')) {
      canvas.drawLine(
        const Offset(22, 2),
        const Offset(40, -28),
        stroke(const Color(0xFFCFD8DC), 4.5),
      );
      canvas.drawLine(
        const Offset(18, -4),
        const Offset(30, 4),
        stroke(const Color(0xFFF0BE28), 4),
      );
    } else if (hasExtra('lantern')) {
      canvas.drawLine(
        const Offset(23, 0),
        const Offset(23, 12),
        stroke(const Color(0xFF455A64), 2),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(16, 12, 30, 28),
          const Radius.circular(4),
        ),
        fill(const Color(0xFF37474F)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(18, 15, 28, 25),
          const Radius.circular(3),
        ),
        fill(const Color(0xFFFFD54F)),
      );
    } else if (hasExtra('coffee_cup')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(16, -6, 30, 10),
          const Radius.circular(3),
        ),
        fill(Colors.white),
      );
      canvas.drawRect(
        const Rect.fromLTRB(16, -2, 30, 4),
        fill(const Color(0xFF0E6B53)),
      );
    } else if (hasExtra('book')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(14, -8, 32, 12),
          const Radius.circular(3),
        ),
        fill(const Color(0xFF0E6B53)),
      );
      canvas.drawLine(
        const Offset(17, -4),
        const Offset(28, -4),
        stroke(const Color(0xFFF0BE28), 2),
      );
    } else if (hasExtra('camera')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(12, -8, 34, 8),
          const Radius.circular(4),
        ),
        fill(const Color(0xFF37474F)),
      );
      canvas.drawCircle(
        const Offset(23, 0),
        5,
        fill(const Color(0xFF90CAF9)),
      );
    } else if (hasExtra('balloon')) {
      canvas.drawLine(
        const Offset(22, 0),
        const Offset(34, -34),
        stroke(Colors.white70, 1.8),
      );
      canvas.drawOval(
        const Rect.fromLTRB(23, -62, 47, -34),
        fill(const Color(0xFFEF5350)),
      );
      canvas.drawCircle(
        const Offset(31, -52),
        3,
        fill(Colors.white.withValues(alpha: 0.65)),
      );
    }
    canvas.restore();

    if (hasExtra('soccer_ball')) {
      canvas.drawCircle(const Offset(146, 184), 12, fill(Colors.white));
      canvas.drawCircle(
        const Offset(146, 184),
        12,
        stroke(const Color(0xFF263238), 1.8),
      );
      canvas.drawCircle(
        const Offset(146, 184),
        4.2,
        fill(const Color(0xFF263238)),
      );
    }
  }

  void _paintHeadwear(
    Canvas canvas,
    Paint Function(Color) fill,
    Paint Function(Color, double) stroke,
    Path Function(List<double>) poly,
  ) {
    if (hasExtra('party_hat')) {
      canvas.drawPath(poly([80, 44, 100, 8, 120, 44]), fill(const Color(0xFFE95C78)));
      canvas.drawLine(
        const Offset(87, 32),
        const Offset(113, 32),
        stroke(const Color(0xFFFCD34D), 3.5),
      );
      canvas.drawCircle(const Offset(100, 8), 5.5, fill(const Color(0xFFFCD34D)));
    }
    if (hasExtra('tarboosh')) {
      canvas.drawPath(
        poly([76, 46, 82, 18, 118, 18, 124, 46]),
        fill(const Color(0xFFB71C1C)),
      );
      canvas.drawLine(
        const Offset(100, 18),
        const Offset(124, 34),
        stroke(const Color(0xFFF0BE28), 3),
      );
    }
    if (hasExtra('flower_crown')) {
      for (final x in const [68.0, 84.0, 100.0, 116.0, 132.0]) {
        canvas.drawCircle(Offset(x, 45), 6.5, fill(const Color(0xFFF48FB1)));
        canvas.drawCircle(Offset(x, 45), 2.8, fill(const Color(0xFFFDD835)));
      }
    }
    if (hasExtra('aviator_goggles')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(54, 42, 146, 56),
          const Radius.circular(6),
        ),
        fill(const Color(0xFF5D4037)),
      );
      for (final x in const [82.0, 118.0]) {
        canvas.drawOval(
          Rect.fromLTRB(x - 14, 38, x + 14, 58),
          fill(const Color(0xFF8D6E63)),
        );
        canvas.drawOval(
          Rect.fromLTRB(x - 10, 41, x + 10, 55),
          fill(const Color(0xFFFFCA28)),
        );
      }
    }
    if (hasExtra('wizard_hat')) {
      canvas.drawOval(
        const Rect.fromLTRB(56, 36, 144, 52),
        fill(const Color(0xFF512DA8)),
      );
      canvas.drawPath(
        poly([72, 42, 106, 2, 128, 42]),
        fill(const Color(0xFF673AB7)),
      );
      canvas.drawCircle(const Offset(102, 24), 4, fill(const Color(0xFFFFD54F)));
      canvas.drawCircle(const Offset(90, 34), 2.8, fill(const Color(0xFFFFD54F)));
    }
    if (hasExtra('star_halo')) {
      canvas.drawOval(
        const Rect.fromLTRB(68, 12, 132, 26),
        stroke(const Color(0xFFFCD34D), 4.5),
      );
    }
    if (hasExtra('knight_visor')) {
      canvas.drawArc(
        const Rect.fromLTRB(62, 22, 138, 72),
        math.pi,
        math.pi,
        true,
        fill(const Color(0xFF78909C)),
      );
      canvas.drawPath(
        poly([95, 22, 100, 4, 112, 16, 105, 24]),
        fill(const Color(0xFFD32F2F)),
      );
    }
  }

  void _paintEyewear(
    Canvas canvas,
    Paint Function(Color) fill,
    Paint Function(Color, double) stroke,
  ) {
    if (hasExtra('round_glasses')) {
      final rim = stroke(const Color(0xFFD49B35), 3.2);
      canvas.drawCircle(const Offset(72, 82), 14, rim);
      canvas.drawCircle(const Offset(128, 82), 14, rim);
      canvas.drawLine(const Offset(86, 82), const Offset(114, 82), rim);
    }
    if (hasExtra('heart_glasses')) {
      final lens = fill(const Color(0xFFEC407A).withValues(alpha: 0.85));
      for (final x in const [72.0, 128.0]) {
        canvas.drawCircle(Offset(x - 6, 78), 8, lens);
        canvas.drawCircle(Offset(x + 6, 78), 8, lens);
        canvas.drawOval(Rect.fromLTRB(x - 11, 78, x + 11, 95), lens);
      }
      canvas.drawLine(
        const Offset(86, 80),
        const Offset(114, 80),
        stroke(const Color(0xFFAD1457), 3),
      );
    }
    if (hasExtra('monocle')) {
      final rim = stroke(const Color(0xFFF0BE28), 3);
      canvas.drawCircle(const Offset(128, 82), 13, rim);
      canvas.drawLine(const Offset(141, 86), const Offset(146, 118), rim);
    }
    if (hasExtra('cyber_visor')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(50, 70, 150, 94),
          const Radius.circular(11),
        ),
        fill(const Color(0xFF00ACC1).withValues(alpha: 0.86)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(50, 70, 150, 94),
          const Radius.circular(11),
        ),
        stroke(const Color(0xFF80DEEA), 2.5),
      );
      canvas.drawLine(
        const Offset(60, 77),
        const Offset(138, 77),
        stroke(Colors.white.withValues(alpha: 0.7), 2),
      );
    }
  }

  void _paintBackAuras(Canvas canvas, double t) {
    if (hasExtra('aura_rainbow')) {
      const colors = [
        Color(0xFFFF6B6B),
        Color(0xFFFFD166),
        Color(0xFF06D6A0),
        Color(0xFF4EA8DE),
      ];
      for (var i = 0; i < colors.length; i++) {
        final inset = i * 6.0;
        canvas.drawArc(
          Rect.fromLTRB(14 + inset, 26 + inset, 186 - inset, 180 - inset),
          math.pi,
          math.pi,
          false,
          Paint()
            ..color = colors[i].withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _paintFrontAuras(
    Canvas canvas,
    double t,
    Paint Function(Color) fill,
    Paint Function(Color, double) stroke,
  ) {
    if (hasExtra('aura_sparkles') || dance == FanakDance.victory) {
      final pulse = 0.7 + 0.3 * math.sin(t * 2);
      final starPaint = fill(
        const Color(0xFFFCD34D).withValues(alpha: 0.9 * pulse),
      );
      for (final pt in const [
        Offset(24, 38),
        Offset(174, 42),
        Offset(18, 128),
        Offset(180, 120),
      ]) {
        canvas.drawCircle(pt, 4.0 * pulse, starPaint);
        canvas.drawLine(
          Offset(pt.dx - 7, pt.dy),
          Offset(pt.dx + 7, pt.dy),
          stroke(const Color(0xFFFFF59D), 2),
        );
        canvas.drawLine(
          Offset(pt.dx, pt.dy - 7),
          Offset(pt.dx, pt.dy + 7),
          stroke(const Color(0xFFFFF59D), 2),
        );
      }
    }
    if (hasExtra('aura_hearts')) {
      final dy = 4 * math.sin(t);
      final heartPaint = fill(const Color(0xFFEC407A));
      for (final pt in [Offset(24, 62 - dy), Offset(174, 54 + dy)]) {
        canvas.drawCircle(Offset(pt.dx - 3.5, pt.dy), 4, heartPaint);
        canvas.drawCircle(Offset(pt.dx + 3.5, pt.dy), 4, heartPaint);
        canvas.drawOval(
          Rect.fromLTRB(pt.dx - 6, pt.dy, pt.dx + 6, pt.dy + 9),
          heartPaint,
        );
      }
    }
    if (hasExtra('aura_music') || dance == FanakDance.groove) {
      final dy = 5 * math.sin(t * 2);
      final notePaint = fill(const Color(0xFF7E57C2));
      final noteStroke = stroke(const Color(0xFF7E57C2), 2.5);
      for (final pt in [Offset(22, 48 + dy), Offset(174, 64 - dy)]) {
        canvas.drawCircle(pt, 4.5, notePaint);
        canvas.drawLine(
          Offset(pt.dx + 4, pt.dy),
          Offset(pt.dx + 4, pt.dy - 14),
          noteStroke,
        );
        canvas.drawLine(
          Offset(pt.dx + 4, pt.dy - 14),
          Offset(pt.dx + 12, pt.dy - 11),
          noteStroke,
        );
      }
    }
    if (hasExtra('companion_butterfly')) {
      final bx = 172 + 4 * math.cos(t);
      final by = 36 + 5 * math.sin(t * 2);
      final wing = 6 + 2 * math.sin(t * 4);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bx - 5, by), width: wing, height: 10),
        fill(const Color(0xFF4FC3F7)),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bx + 5, by), width: wing, height: 10),
        fill(const Color(0xFF81D4FA)),
      );
      canvas.drawLine(
        Offset(bx, by - 5),
        Offset(bx, by + 5),
        stroke(const Color(0xFF263238), 2.2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FanakPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.level != level ||
      oldDelegate.growth != growth ||
      !_sameSet(oldDelegate.outfit, outfit) ||
      !_sameSet(oldDelegate.shopWorn, shopWorn) ||
      oldDelegate.costume != costume ||
      !_sameStringSet(oldDelegate.extraAccessories, extraAccessories) ||
      oldDelegate.dance != dance ||
      oldDelegate.breath != breath ||
      oldDelegate.phase != phase;
}

bool _sameSet(Set<int>? a, Set<int>? b) =>
    a == b ||
    (a != null && b != null && a.length == b.length && a.containsAll(b));

bool _sameStringSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);
