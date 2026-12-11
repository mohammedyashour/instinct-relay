import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/game_points.dart';
import '../services/interests.dart';
import '../services/relay_api.dart';
import '../services/steps_goal.dart';
import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/ui_kit.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.data,
    required this.loading,
    required this.onOpen,
    required this.onChanged,
    required this.themeMode,
    required this.onToggleTheme,
  });

  final Map<String, dynamic> data;
  final bool loading;
  final ValueChanged<String> onOpen;
  final VoidCallback onChanged;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final connected = data['serviceEnabled'] == true;
    final screenMode = data['screenMode'] == true;
    // Unified wallet: level displays advance from lifetime earnings;
    // counters show the same spendable balance everywhere.
    final lifetime = GamePoints.shared.lifetime;
    final points = GamePoints.shared.total;
    final isMuslim = (data['religion']?.toString() ?? 'muslim') != 'christian';
    final habitKeys = isMuslim
        ? const ['p', 's', 'g', 'm']
        : const ['s', 'g', 'm'];
    final habits = data['habits'] is Map
        ? Map<String, dynamic>.from(data['habits'] as Map)
        : <String, dynamic>{};
    var completedHabits = 0;
    for (final k in habitKeys) {
      if ((habits[k] as Map?)?['state'] == 1) completedHabits++;
    }

    final prayer = data['prayer'] is Map
        ? Map<String, dynamic>.from(data['prayer'] as Map)
        : <String, dynamic>{};
    final prayerNames =
        (prayer['names'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final prayerTimes =
        (prayer['times'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];

    return RefreshIndicator(
      color: p.emerald,
      onRefresh: () async {
        HapticFeedback.lightImpact();
        onChanged();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
        children: [
          _HeaderRow(onToggleTheme: onToggleTheme),
          const SizedBox(height: 16),
          _HeroBannerCard(
            points: lifetime,
            onOpen: onOpen,
          ),
          const SizedBox(height: 12),
          _StatusRow(
            connected: connected,
            loading: loading,
            screenMode: screenMode,
            lastOk: (data['lastOk'] as num?)?.toInt() ?? 0,
            lastCommand: (data['lastCommand'] ?? '').toString().trim(),
            lastError: (data['lastError'] ?? '').toString().trim(),
            onOpenLog: () {
              HapticFeedback.selectionClick();
              onOpen('log');
            },
            points: lifetime,
            onOpenLevels: () {
              HapticFeedback.selectionClick();
              onOpen('pet');
            },
          ),
          const SizedBox(height: 12),
          if (isMuslim && prayerTimes.isNotEmpty) ...[
            _MosquePrayerCard(
              city: prayer['city']?.toString() ?? 'غزة',
              names: prayerNames,
              times: prayerTimes,
            ),
            const SizedBox(height: 12),
          ],
          _DailyAchievementsCard(
            steps: (data['steps'] as num?)?.toInt() ?? 0,
            meters: (data['stepMeters'] as num?)?.toInt() ?? 0,
            kcal: (data['stepKcal'] as num?)?.toInt() ?? 0,
            completedHabits: completedHabits,
            totalHabits: habitKeys.length,
            points: points,
            onOpen: onOpen,
          ),
          const SizedBox(height: 16),
          const _AccentSectionHeader(title: 'أقسام مهمة'),
          const SizedBox(height: 10),
          _ImportantSectionsCarousel(onOpen: onOpen),
          const SizedBox(height: 14),
          const _MotivationalQuoteBanner(),
          ValueListenableBuilder<bool>(
            valueListenable: Interests.done,
            builder: (context, done, _) => done
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SurfaceCard(
                      radius: 18,
                      onTap: () => onOpen('interests'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.interests_rounded, color: p.emerald),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'اختر اهتماماتك لنخصّص لك المحتوى',
                              style: TextStyle(
                                color: p.ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_left_rounded, color: p.muted),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.onToggleTheme});

  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'أهلاً فيك',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text('👋', style: TextStyle(fontSize: 20)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'مساحة واحدة لرحلتك نحو هدفك',
                style: TextStyle(
                  fontSize: 11.5,
                  color: p.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggleTheme,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                'INSTINCT / RELAY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: p.emerald,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroSlideData {
  const _HeroSlideData({
    required this.badge,
    required this.line1,
    required this.line2,
    required this.subtitle,
    required this.cta,
    required this.route,
  });

  final String badge;
  final String line1;
  final String line2;
  final String subtitle;
  final String cta;
  final String route;
}

class _HeroBannerCard extends StatefulWidget {
  const _HeroBannerCard({required this.points, required this.onOpen});

  final int points;
  final ValueChanged<String> onOpen;

  @override
  State<_HeroBannerCard> createState() => _HeroBannerCardState();
}

class _HeroBannerCardState extends State<_HeroBannerCard> {
  int _slide = 0;

  static const _slides = [
    _HeroSlideData(
      badge: 'مستعد لتحقيق المزيد؟',
      line1: 'كلّ يومك',
      line2: 'بمكان واحد',
      subtitle: 'عاداتك، أهدافك، وتقاريرك في مكان واحد',
      cta: 'ابدأ معنا',
      route: 'chat',
    ),
    _HeroSlideData(
      badge: 'مساعدك فنك بجانبك',
      line1: 'ارتقِ بمستواك',
      line2: 'كل يوم',
      subtitle: 'اجمع النقاط، حافظ على السلسلة، وطوّر فنك',
      cta: 'عرض المستوى',
      route: 'pet',
    ),
    _HeroSlideData(
      badge: 'فينكس الصوتي',
      line1: 'تحدّث بحرية',
      line2: 'وسرعة',
      subtitle: 'محادثة صوتية فورية لتنفيذ مهامك وأوامرك',
      cta: 'افتح فينكس',
      route: 'phoenix',
    ),
    _HeroSlideData(
      badge: 'ذكاء بدون إنترنت',
      line1: 'خصوصية كاملة',
      line2: 'على جهازك',
      subtitle: 'نزّل النماذج المحلية واستخدمها في أي وقت',
      cta: 'استعرض النماذج',
      route: 'models',
    ),
  ];

  void _nextSlide(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _slide = (_slide + delta + _slides.length) % _slides.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _slides[_slide];
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final vx = details.primaryVelocity ?? 0;
        if (vx.abs() < 120) return;
        _nextSlide(vx < 0 ? 1 : -1);
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: p.heroStart.withValues(alpha: p.isDark ? 0.48 : 0.25),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: CustomPaint(
                painter: _HeroWavePainter(
                  start: p.heroStart,
                  mid: p.heroMid,
                  end: p.heroEnd,
                ),
                child: Stack(
                  children: [
                    // Translucent target emblem between copy and Fanak
                    PositionedDirectional(
                      end: 132,
                      top: 0,
                      bottom: 20,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.08),
                              border: Border.all(
                                color: const Color(0xFF7AF0BE)
                                    .withValues(alpha: 0.28),
                              ),
                            ),
                            child: Icon(
                              Icons.track_changes_rounded,
                              color: const Color(0xFF9DF5C6)
                                  .withValues(alpha: 0.78),
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        14,
                        136,
                        12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFFCD34D),
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    s.badge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFE7F7F0),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: RelayMotion.fast,
                            child: Column(
                              key: ValueKey(_slide),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.line1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                    height: 1.08,
                                  ),
                                ),
                                Text(
                                  s.line2,
                                  style: const TextStyle(
                                    color: Color(0xFF8EF4CA),
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  s.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFD5EFE3),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 11),
                          PressableScale(
                            onTap: () => widget.onOpen(s.route),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 7.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.14),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    s.cta,
                                    style: const TextStyle(
                                      color: Color(0xFF0A523E),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.arrow_back_rounded,
                                    color: Color(0xFF0A523E),
                                    size: 14,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_slides.length, (i) {
                              final active = i == _slide;
                              return GestureDetector(
                                onTap: () => setState(() => _slide = i),
                                child: AnimatedContainer(
                                  duration: RelayMotion.fast,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: active ? 12 : 5.5,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: 2,
            bottom: 0,
            top: -22,
            child: GestureDetector(
              onTap: () => widget.onOpen('pet'),
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                ),
                child: Image.asset(
                  'assets/images/fanak_hero.png',
                  width: 142,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroWavePainter extends CustomPainter {
  _HeroWavePainter({required this.start, required this.mid, required this.end});

  final Color start;
  final Color mid;
  final Color end;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [start, mid, end],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    final wave1 = Path()
      ..moveTo(0, size.height * 0.44)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.14,
        size.width * 0.56,
        size.height * 0.45,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 0.68,
        size.width,
        size.height * 0.36,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      wave1,
      Paint()..color = const Color(0xFF17A57E).withValues(alpha: 0.24),
    );

    final wave2 = Path()
      ..moveTo(0, size.height * 0.7)
      ..quadraticBezierTo(
        size.width * 0.36,
        size.height * 0.42,
        size.width * 0.72,
        size.height * 0.76,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.9,
        size.width,
        size.height * 0.74,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      wave2,
      Paint()..color = const Color(0xFF042D23).withValues(alpha: 0.34),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroWavePainter oldDelegate) =>
      oldDelegate.start != start ||
      oldDelegate.mid != mid ||
      oldDelegate.end != end;
}

class _StatusRow extends StatefulWidget {
  const _StatusRow({
    required this.connected,
    required this.loading,
    required this.screenMode,
    required this.lastOk,
    required this.lastCommand,
    required this.lastError,
    required this.onOpenLog,
    required this.points,
    required this.onOpenLevels,
  });

  final VoidCallback onOpenLog;
  final bool connected;
  final bool loading;
  final bool screenMode;
  final int lastOk;
  final String lastCommand;
  final String lastError;
  final int points;
  final VoidCallback onOpenLevels;

  @override
  State<_StatusRow> createState() => _StatusRowState();
}

class _StatusRowState extends State<_StatusRow> {
  String _link = '';

  bool get connected => widget.connected;
  bool get loading => widget.loading;
  int get lastOk => widget.lastOk;
  String get lastCommand => widget.lastCommand;
  String get lastError => widget.lastError;
  int get points => widget.points;
  VoidCallback get onOpenLevels => widget.onOpenLevels;

  bool get _linked => _link == 'linked';

  @override
  void initState() {
    super.initState();
    _readLink();
  }

  @override
  void didUpdateWidget(covariant _StatusRow old) {
    super.didUpdateWidget(old);
    if (old.lastOk != widget.lastOk || old.loading != widget.loading) {
      _readLink();
    }
  }

  Future<void> _readLink() async {
    String st;
    try {
      st = await RelayApi.linkState();
    } catch (_) {
      st = '';
    }
    if (mounted && st != _link) setState(() => _link = st);
  }

  String _stateLabel() {
    if (_link.isEmpty) return loading ? 'جاري الفحص…' : 'متصل';
    if (!_linked) return 'غير مربوط';
    if (!connected) return 'مربوط، الخدمة متوقفة';
    return lastCommand.isEmpty ? 'متصل، بانتظار أوامر' : 'متصل';
  }

  String _subtitleText() {
    if (loading) return 'جاري الفحص…';
    if (_link.isNotEmpty && !_linked) return 'اربطه عبر QR من حسابي';
    if (!connected) {
      return lastError.isNotEmpty ? lastError : 'شغّل الخدمة من الإعدادات';
    }
    if (lastCommand.isNotEmpty) return lastCommand;
    if (lastOk > 0) {
      final ago = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(lastOk),
      );
      if (ago.inSeconds < 60) return 'آخر تواصل منذ ${ago.inSeconds} ثانية';
      if (ago.inMinutes < 60) return 'آخر تواصل منذ ${ago.inMinutes} دقيقة';
      return 'آخر تواصل منذ ${ago.inHours} ساعة';
    }
    return 'للتواصل الفوري مع جهازك';
  }

  Color _pillColor(RelayPalette p) {
    if (!_linked && _link.isNotEmpty) return p.amber;
    if (!connected) return p.danger;
    return p.emerald;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pillColor = _pillColor(p);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SurfaceCard(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              onTap: widget.onOpenLog,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'اتصال إنستينكت',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _subtitleText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: p.muted),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: pillColor.withValues(
                              alpha: p.isDark ? 0.2 : 0.13,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _stateLabel(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: pillColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: p.isDark
                          ? const Color(0xFF192B45)
                          : const Color(0xFFE6F0FF),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.bolt_rounded,
                      color: (!_linked && _link.isNotEmpty) || !connected
                          ? p.muted
                          : const Color(0xFF2F7CF6),
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _FanakLevelCard(points: points, onTap: onOpenLevels),
          ),
        ],
      ),
    );
  }
}

class _FanakLevelCard extends StatelessWidget {
  const _FanakLevelCard({required this.points, required this.onTap});

  final int points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final level = FanakProgression.levelOf(points);
    return SurfaceCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'فَنَك',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$level',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'المستوى $level',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: p.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'عرض المستوى',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: p.emerald,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.arrow_back_rounded,
                      size: 13,
                      color: p.emerald,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.isDark
                  ? const Color(0xFF19382E)
                  : const Color(0xFFEAF7F1),
              shape: BoxShape.circle,
              border: Border.all(
                color: p.emerald.withValues(alpha: 0.16),
              ),
            ),
            child: ClipOval(
              child: FanakMascot(points: points, size: 46, animate: false),
            ),
          ),
        ],
      ),
    );
  }
}

class _MosquePrayerCard extends StatefulWidget {
  const _MosquePrayerCard({
    required this.city,
    required this.names,
    required this.times,
  });

  final String city;
  final List<String> names;
  final List<String> times;

  @override
  State<_MosquePrayerCard> createState() => _MosquePrayerCardState();
}

class _MosquePrayerCardState extends State<_MosquePrayerCard> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<({String name, String time, IconData icon})> _displayList() {
    final count = widget.names.length < widget.times.length
        ? widget.names.length
        : widget.times.length;
    final list = <({String name, String time, IconData icon})>[];
    for (var i = 0; i < count; i++) {
      final n = widget.names[i];
      list.add((name: n, time: widget.times[i], icon: _iconForPrayer(n)));
    }
    return list;
  }

  static IconData _iconForPrayer(String name) {
    if (name.contains('فجر')) return Icons.nights_stay_outlined;
    if (name.contains('شروق')) return Icons.wb_twilight_rounded;
    if (name.contains('ظهر')) return Icons.wb_sunny_rounded;
    if (name.contains('عصر')) return Icons.light_mode_outlined;
    if (name.contains('مغرب')) return Icons.wb_twilight_rounded;
    return Icons.bedtime_rounded;
  }

  ({int index, String name, String time, int remainingMinutes})? _findNext(
    List<({String name, String time, IconData icon})> items,
  ) {
    if (items.isEmpty) return null;
    final now = DateTime.now();
    final nowMins = now.hour * 60 + now.minute;
    for (var i = 0; i < items.length; i++) {
      final parts = items[i].time.split(':');
      if (parts.length != 2) continue;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) continue;
      final pMins = h * 60 + m;
      if (pMins > nowMins) {
        return (
          index: i,
          name: items[i].name,
          time: items[i].time,
          remainingMinutes: pMins - nowMins,
        );
      }
    }
    final parts = items[0].time.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 0;
      return (
        index: 0,
        name: items[0].name,
        time: items[0].time,
        remainingMinutes: (24 * 60 - nowMins) + (h * 60 + m),
      );
    }
    return null;
  }

  void _scrollBy(double delta) {
    if (!_scroll.hasClients) return;
    HapticFeedback.selectionClick();
    final target = (_scroll.offset + delta).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: RelayMotion.fast,
      curve: RelayMotion.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = _displayList();
    final next = _findNext(items);
    final remH = ((next?.remainingMinutes ?? 0) ~/ 60).toString().padLeft(
      2,
      '0',
    );
    final remM = ((next?.remainingMinutes ?? 0) % 60).toString().padLeft(
      2,
      '0',
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [p.heroStart, p.prayerBg, const Color(0xFF043025)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: p.heroStart.withValues(alpha: p.isDark ? 0.45 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -8,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Colors.white, Colors.white, Colors.transparent],
                    stops: [0.0, 0.55, 1.0],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: SvgPicture.asset(
                    p.isDark
                        ? 'assets/svg/mosque-night.svg'
                        : 'assets/svg/mosque-sunset.svg',
                    width: 210,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerLeft,
                    placeholderBuilder: (_) => const SizedBox(
                      width: 180,
                      child: CustomPaint(painter: _MosquePainter()),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 13.5,
                              color: Color(0xFFD2EFE2),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'مواقيت الصلاة · ${widget.city}',
                              style: const TextStyle(
                                color: Color(0xFFD5F0E4),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF159B74),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFF8EF4CA)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                next?.name ?? 'الصلاة',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              next?.time ?? '--:--',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.access_time_rounded,
                              size: 13,
                              color: Color(0xFFC5E5D6),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'المتبقي $remH:$remM',
                              style: const TextStyle(
                                color: Color(0xFFCFEADF),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _CircleChevronBtn(
                        icon: Icons.chevron_right_rounded,
                        darkGlass: true,
                        onTap: () => _scrollBy(-90),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scroll,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(items.length, (i) {
                              final isNext = next?.index == i;
                              return Container(
                                width: 54,
                                margin: EdgeInsetsDirectional.only(
                                  end: i == items.length - 1 ? 0 : 5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isNext
                                      ? const Color(0xFF159B74)
                                      : const Color(0x70062D23),
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: isNext
                                        ? const Color(0xFF8EF4CA)
                                        : Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      items[i].icon,
                                      size: 13,
                                      color: isNext
                                          ? const Color(0xFFFDE68A)
                                          : const Color(0xFFCDE9DC),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      items[i].name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isNext
                                            ? Colors.white
                                            : const Color(0xFFCFE6DB),
                                        fontSize: 10,
                                        fontWeight: isNext
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      items[i].time,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      _CircleChevronBtn(
                        icon: Icons.chevron_left_rounded,
                        darkGlass: true,
                        onTap: () => _scrollBy(90),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyAchievementsCard extends StatefulWidget {
  const _DailyAchievementsCard({
    required this.steps,
    required this.meters,
    required this.kcal,
    required this.completedHabits,
    required this.totalHabits,
    required this.points,
    required this.onOpen,
  });

  final int steps;
  final int meters;
  final int kcal;
  final int completedHabits;
  final int totalHabits;
  final int points;
  final ValueChanged<String> onOpen;

  @override
  State<_DailyAchievementsCard> createState() => _DailyAchievementsCardState();
}

class _DailyAchievementsCardState extends State<_DailyAchievementsCard> {
  int _index = 0;

  void _cycle(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _index = (_index + delta + 3) % 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ValueListenableBuilder<int>(
      valueListenable: StepsGoal.notifier,
      builder: (context, goal, _) {
        final safeGoal = goal > 0 ? goal : 5000;
        final String title;
        final String mainNumber;
        final String line1;
        final String line2;
        final IconData line1Icon;
        final IconData ringIcon;
        final double progress;
        final String route;

        if (_index == 0) {
          title = 'إنجازات اليوم';
          mainNumber = '${widget.steps}';
          line1Icon = Icons.directions_walk_rounded;
          line1 = 'من $safeGoal خطوة';
          line2 =
              'أكملت ${widget.completedHabits} من ${widget.totalHabits} عادات · ${widget.points} نقطة';
          ringIcon = Icons.directions_walk_rounded;
          progress = (widget.steps / safeGoal).clamp(0.0, 1.0);
          route = 'steps';
        } else if (_index == 1) {
          title = 'عاداتك اليوم';
          mainNumber = '${widget.completedHabits}/${widget.totalHabits}';
          line1Icon = Icons.check_circle_outline_rounded;
          line1 = 'إنجاز اليوم ${(widget.completedHabits * 100 ~/ (widget.totalHabits > 0 ? widget.totalHabits : 1))}%';
          line2 = '${widget.meters} متر  ·  ${widget.kcal} سعرة';
          ringIcon = Icons.favorite_rounded;
          progress = widget.totalHabits > 0
              ? (widget.completedHabits / widget.totalHabits).clamp(0.0, 1.0)
              : 0.0;
          route = 'habits';
        } else {
          final lvl = FanakProgression.levelOf(widget.points);
          title = 'نقاطك ومستواك';
          mainNumber = '${widget.points}';
          line1Icon = Icons.auto_awesome_rounded;
          line1 = 'المستوى $lvl · ${FanakProgression.titleForLevel(lvl)}';
          line2 = 'اضغط لعرض رفيقك فَنَك والمكافآت';
          ringIcon = Icons.emoji_events_rounded;
          progress = FanakProgression.progressToNext(widget.points).clamp(
            0.0,
            1.0,
          );
          route = 'pet';
        }

        return Column(
          children: [
            GestureDetector(
              onHorizontalDragEnd: (d) {
                final vx = d.primaryVelocity ?? 0;
                if (vx.abs() > 100) _cycle(vx < 0 ? 1 : -1);
              },
              child: SurfaceCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                onTap: () => widget.onOpen(route),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Color(0xFF0E946E),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                mainNumber,
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.emoji_events_rounded,
                                color: Color(0xFFF59E0B),
                                size: 20,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(line1Icon, size: 13, color: p.emerald),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  line1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                Icons.bar_chart_rounded,
                                size: 13,
                                color: p.emerald,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  line2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.emerald,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 82,
                      height: 82,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 82,
                            height: 82,
                            child: CircularProgressIndicator(
                              value: progress <= 0 ? 0.08 : progress,
                              strokeWidth: 7.5,
                              strokeCap: StrokeCap.round,
                              backgroundColor: p.mintSoft,
                              valueColor: AlwaysStoppedAnimation(p.emeraldGlow),
                            ),
                          ),
                          Icon(ringIcon, color: p.emerald, size: 30),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                final active = i == _index;
                return GestureDetector(
                  onTap: () => setState(() => _index = i),
                  child: AnimatedContainer(
                    duration: RelayMotion.fast,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 14 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active ? p.emerald : p.line,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                );
              }),
            ),
          ],
        );
      },
    );
  }
}

class _AccentSectionHeader extends StatelessWidget {
  const _AccentSectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Container(
          width: 3.5,
          height: 16,
          decoration: BoxDecoration(
            color: p.emerald,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
      ],
    );
  }
}

class _SectionTileDef {
  const _SectionTileDef({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.tintBg,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color tintBg;
  final String route;
}

class _ImportantSectionsCarousel extends StatefulWidget {
  const _ImportantSectionsCarousel({required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  State<_ImportantSectionsCarousel> createState() =>
      _ImportantSectionsCarouselState();
}

class _ImportantSectionsCarouselState
    extends State<_ImportantSectionsCarousel> {
  final ScrollController _scroll = ScrollController();

  static const _tiles = [
    _SectionTileDef(
      title: 'المصحف',
      subtitle: 'قراءة بدون إنترنت',
      icon: Icons.menu_book_rounded,
      accent: Color(0xFF047857),
      tintBg: Color(0xFFD1FAE5),
      route: 'quran',
    ),
    _SectionTileDef(
      title: 'المسبحة',
      subtitle: 'عدّاد الذكر',
      icon: Icons.radio_button_checked_rounded,
      accent: Color(0xFF006B55),
      tintBg: Color(0xFFDDF1E9),
      route: 'tasbih',
    ),
    _SectionTileDef(
      title: 'الأذكار',
      subtitle: 'أذكار الصباح والمساء',
      icon: Icons.auto_awesome_rounded,
      accent: Color(0xFF006B55),
      tintBg: Color(0xFFDDF1E9),
      route: 'adhkar',
    ),
    _SectionTileDef(
      title: 'التذكيرات',
      subtitle: 'تنبيهات مهمة',
      icon: Icons.bar_chart_rounded,
      accent: Color(0xFF0E946E),
      tintBg: Color(0xFFE0F7EE),
      route: 'reminders',
    ),
    _SectionTileDef(
      title: 'العادات',
      subtitle: 'حدّد أهدافك',
      icon: Icons.track_changes_rounded,
      accent: Color(0xFF2583E6),
      tintBg: Color(0xFFE3F0FE),
      route: 'habits',
    ),
    _SectionTileDef(
      title: 'الذاكرة',
      subtitle: 'بياناتك ومعلوماتك',
      icon: Icons.layers_rounded,
      accent: Color(0xFF149B74),
      tintBg: Color(0xFFDCF5EE),
      route: 'memory',
    ),
    _SectionTileDef(
      title: 'فينكس',
      subtitle: 'المساعد الصوتي',
      icon: Icons.emoji_events_rounded,
      accent: Color(0xFF8B4CE6),
      tintBg: Color(0xFFF3E8FD),
      route: 'phoenix',
    ),
    _SectionTileDef(
      title: 'المحادثة',
      subtitle: 'محادثتك مع المساعد',
      icon: Icons.chat_bubble_rounded,
      accent: Color(0xFF0E8F68),
      tintBg: Color(0xFFE0F5ED),
      route: 'chat',
    ),
    _SectionTileDef(
      title: 'النماذج',
      subtitle: 'الذكاء المحلي',
      icon: Icons.hub_rounded,
      accent: Color(0xFF4F46E5),
      tintBg: Color(0xFFE8ECFE),
      route: 'models',
    ),
    _SectionTileDef(
      title: 'الخطوات',
      subtitle: 'تابع نشاطك',
      icon: Icons.directions_walk_rounded,
      accent: Color(0xFF0891B2),
      tintBg: Color(0xFFE0F7FA),
      route: 'steps',
    ),
    _SectionTileDef(
      title: 'إنشاء صور',
      subtitle: 'توليد بالذكاء',
      icon: Icons.auto_awesome_rounded,
      accent: Color(0xFFDB2777),
      tintBg: Color(0xFFFCE7F3),
      route: 'images',
    ),
    _SectionTileDef(
      title: 'كود الجوال',
      subtitle: 'محرر ومساعد',
      icon: Icons.code_rounded,
      accent: Color(0xFF0F766E),
      tintBg: Color(0xFFE2F5F2),
      route: 'code',
    ),
    _SectionTileDef(
      title: 'الألعاب',
      subtitle: 'العب ضد فنك',
      icon: Icons.sports_esports_rounded,
      accent: Color(0xFF7C3AED),
      tintBg: Color(0xFFEDE9FE),
      route: 'games',
    ),
    _SectionTileDef(
      title: 'الاقتران',
      subtitle: 'ربط عبر QR',
      icon: Icons.qr_code_2_rounded,
      accent: Color(0xFF0284C7),
      tintBg: Color(0xFFE0F2FE),
      route: 'pair',
    ),
    _SectionTileDef(
      title: 'سجل الأوامر',
      subtitle: 'آخر النشاط',
      icon: Icons.history_rounded,
      accent: Color(0xFF059669),
      tintBg: Color(0xFFECFDF5),
      route: 'log',
    ),
    _SectionTileDef(
      title: 'حسابي',
      subtitle: 'بياناتك والربط',
      icon: Icons.person_rounded,
      accent: Color(0xFF047857),
      tintBg: Color(0xFFD1FAE5),
      route: 'account',
    ),
    _SectionTileDef(
      title: 'الإعدادات',
      subtitle: 'تحكم كامل',
      icon: Icons.settings_rounded,
      accent: Color(0xFF475569),
      tintBg: Color(0xFFF1F5F9),
      route: 'settings',
    ),
  ];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Arrows removed per feedback: they clipped at the screen edges;
    // swipe scrolling still works.
    return SizedBox(
      height: 108,
      child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              itemCount: _tiles.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final t = _tiles[i];
                return SizedBox(
                  width: 88,
                  child: SurfaceCard(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 10,
                    ),
                    onTap: () => widget.onOpen(t.route),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.isDark
                                ? t.accent.withValues(alpha: 0.22)
                                : t.tintBg,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(t.icon, color: t.accent, size: 21),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 9.5, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
  }
}

class _CircleChevronBtn extends StatelessWidget {
  const _CircleChevronBtn({
    required this.icon,
    required this.onTap,
    this.darkGlass = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool darkGlass;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: darkGlass
              ? Colors.white.withValues(alpha: 0.16)
              : p.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: darkGlass ? Colors.white.withValues(alpha: 0.22) : p.line,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: darkGlass ? Colors.white : p.ink,
        ),
      ),
    );
  }
}

class _MotivationalQuoteBanner extends StatefulWidget {
  const _MotivationalQuoteBanner();

  @override
  State<_MotivationalQuoteBanner> createState() =>
      _MotivationalQuoteBannerState();
}

class _MotivationalQuoteBannerState extends State<_MotivationalQuoteBanner> {
  int _idx = 0;

  static const _quotes = [
    '"خطوة صغيرة اليوم .. تصنع فرقاً كبيراً غداً"',
    '"الاستمرارية الهادئة تصنع نتائج لا تُصدق"',
    '"ابدأ بما تستطيع، وأكمل كل يوم بثبات"',
    '"وقتك وعاداتك استثمارك الأهم في نفسك"',
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _idx = (_idx + 1) % _quotes.length);
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: p.isDark
                  ? [const Color(0xFF0E372B), const Color(0xFF144738)]
                  : [const Color(0xFFD9F3EA), const Color(0xFFEEFAF5)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: p.emerald.withValues(alpha: p.isDark ? 0.28 : 0.14),
            ),
          ),
          child: Stack(
            children: [
              // Botanical leaf decoration on right (start in RTL)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                child: SizedBox(
                  width: 64,
                  child: CustomPaint(painter: _LeafCornerPainter()),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(52, 13, 14, 13),
                child: Row(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: RelayMotion.fast,
                        child: Text(
                          _quotes[_idx],
                          key: ValueKey(_idx),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.isDark
                                ? const Color(0xFFD9F7EB)
                                : const Color(0xFF0E362A),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lightbulb_rounded,
                        color: Color(0xFFF59E0B),
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeafCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final leaf1 = Path()
      ..moveTo(size.width * 0.95, size.height)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.72,
        size.width * 0.56,
        size.height * 0.25,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.42,
        size.width * 0.95,
        size.height,
      )
      ..close();
    canvas.drawPath(
      leaf1,
      Paint()..color = const Color(0xFF109972).withValues(alpha: 0.24),
    );

    final leaf2 = Path()
      ..moveTo(size.width * 0.72, size.height)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.78,
        size.width * 0.28,
        size.height * 0.44,
      )
      ..quadraticBezierTo(
        size.width * 0.65,
        size.height * 0.52,
        size.width * 0.72,
        size.height,
      )
      ..close();
    canvas.drawPath(
      leaf2,
      Paint()..color = const Color(0xFF0B6F52).withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Simple code-drawn mosque fallback when SVG is unavailable.
class _MosquePainter extends CustomPainter {
  const _MosquePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawCircle(
      Offset(w * 0.55, h * 0.62),
      w * 0.38,
      Paint()
        ..shader =
            const RadialGradient(colors: [Color(0x66FFB35C), Color(0x00FFB35C)])
                .createShader(
                  Rect.fromCircle(
                    center: Offset(w * 0.55, h * 0.62),
                    radius: w * 0.38,
                  ),
                ),
    );
    final body = Paint()..color = const Color(0xFF0A3F33);
    final trim = Paint()..color = const Color(0xFF1B7A62);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.30, h * 0.66, w * 0.50, h * 0.34),
      body,
    );
    final dome = Path()
      ..moveTo(w * 0.36, h * 0.66)
      ..quadraticBezierTo(w * 0.55, h * 0.28, w * 0.74, h * 0.66)
      ..close();
    canvas.drawPath(dome, body);
    canvas.drawPath(
      dome,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = trim.color,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.545, h * 0.22, w * 0.01, h * 0.1),
      trim,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.12, h * 0.34, w * 0.07, h * 0.66),
      body,
    );
    final cap = Path()
      ..moveTo(w * 0.11, h * 0.34)
      ..lineTo(w * 0.155, h * 0.2)
      ..lineTo(w * 0.20, h * 0.34)
      ..close();
    canvas.drawPath(cap, body);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.10, h * 0.46, w * 0.11, h * 0.025),
      trim,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
