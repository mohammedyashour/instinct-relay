import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../services/steps_goal.dart';
import '../services/interests.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../services/safe_call.dart';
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
    final points = (data['points'] as num?)?.toInt() ?? 0;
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
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          _HeaderRow(onToggleTheme: onToggleTheme),
          const SizedBox(height: 20),
          _HeroBannerCard(
            onStartTap: () => onOpen('chat'),
            points: points,
            onPetTap: () => onOpen('pet'),
          ),
          const SizedBox(height: 12),
          _StatusRow(
            connected: connected,
            loading: loading,
            screenMode: screenMode,
            lastOk: (data['lastOk'] as num?)?.toInt() ?? 0,
            lastCommand: (data['lastCommand'] ?? '').toString().trim(),
            lastError: (data['lastError'] ?? '').toString().trim(),
            onToggleService: () {},
            onOpenLog: () {
              HapticFeedback.selectionClick();
              onOpen('log');
            },
            points: points,
            onOpenLevels: () => onOpen('levels'),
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
          _StepsCard(
            steps: (data['steps'] as num?)?.toInt() ?? 0,
            meters: (data['stepMeters'] as num?)?.toInt() ?? 0,
            kcal: (data['stepKcal'] as num?)?.toInt() ?? 0,
            onTap: () => onOpen('steps'),
          ),
          const SizedBox(height: 12),
          _DailyActivityBar(
            completedHabits: completedHabits,
            totalHabits: habitKeys.length,
            points: points,
            onTap: () => onOpen('habits'),
          ),
          const SizedBox(height: 18),
          ValueListenableBuilder<bool>(
            valueListenable: Interests.done,
            builder: (context, done, _) => done
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SurfaceCard(
                      onTap: () => onOpen('interests'),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.interests_rounded, color: context.palette.emerald),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'اختر اهتماماتك لنخصّص لك المحتوى',
                              style: TextStyle(
                                color: context.palette.ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_left_rounded, color: context.palette.muted),
                        ],
                      ),
                    ),
                  ),
          ),
          const _AccentSectionHeader(title: 'الأقسام'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.15,
            children: [
              _SectionMenuCard(
                svg: 'icon-chat',
                icon: Icons.chat_bubble_rounded,
                title: 'المحادثة',
                subtitle: 'محادثتك مع المساعد',
                iconColor: const Color(0xFF12906F),
                onTap: () => onOpen('chat'),
              ),
              _SectionMenuCard(
                svg: 'icon-reminders',
                icon: Icons.notifications_active_rounded,
                title: 'التذكيرات',
                subtitle: 'تنظيم مهامك ومواعيدك',
                iconColor: const Color(0xFF3B82F6),
                onTap: () => onOpen('reminders'),
              ),
              _SectionMenuCard(
                icon: Icons.favorite_rounded,
                title: 'العادات',
                subtitle: 'معلومات ونصائح وأكثر',
                iconColor: const Color(0xFF16A34A),
                onTap: () => onOpen('habits'),
              ),
              _SectionMenuCard(
                icon: Icons.psychology_rounded,
                title: 'الذاكرة',
                subtitle: 'بياناتك ومعلوماتك',
                iconColor: const Color(0xFFC026D3),
                onTap: () => onOpen('memory'),
              ),
              _SectionMenuCard(
                svg: 'icon-account',
                icon: Icons.person_rounded,
                title: 'حسابي',
                subtitle: 'إدارة حسابك',
                iconColor: const Color(0xFF0E8F68),
                onTap: () => onOpen('account'),
              ),
              _SectionMenuCard(
                icon: Icons.article_rounded,
                title: 'النماذج',
                subtitle: 'تنزيل وإدارة النماذج',
                iconColor: const Color(0xFF0E8F68),
                onTap: () => onOpen('models'),
              ),
              _SectionMenuCard(
                icon: Icons.directions_walk_rounded,
                title: 'الخطوات',
                subtitle: 'تابع خطواتك اليومية',
                iconColor: const Color(0xFF168A6B),
                onTap: () => onOpen('steps'),
              ),
              _SectionMenuCard(
                icon: Icons.auto_awesome_rounded,
                title: 'إنشاء صور',
                subtitle: 'ولّد صورة من وصفك',
                iconColor: const Color(0xFF12906F),
                onTap: () => onOpen('images'),
              ),
              _SectionMenuCard(
                icon: Icons.code_rounded,
                title: 'كود الجوال',
                subtitle: 'محرر كود مع مساعد أوفلاين',
                iconColor: const Color(0xFF0F766E),
                onTap: () => onOpen('code'),
              ),
              _SectionMenuCard(
                icon: Icons.sports_esports_rounded,
                title: 'الألعاب',
                subtitle: 'العب ضد موديلات جهازك',
                iconColor: const Color(0xFF7C3AED),
                onTap: () => onOpen('games'),
              ),
              _SectionMenuCard(
                icon: Icons.link_rounded,
                title: 'الاقتران',
                subtitle: 'اربط أجهزتك',
                iconColor: const Color(0xFF0891B2),
                onTap: () => onOpen('pair'),
              ),
              _SectionMenuCard(
                svg: 'icon-command-log',
                icon: Icons.history_rounded,
                title: 'سجل الأوامر',
                subtitle: 'آخر النشاط',
                iconColor: const Color(0xFF0F766E),
                onTap: () => onOpen('log'),
              ),
              _SectionMenuCard(
                icon: Icons.settings_rounded,
                title: 'الإعدادات',
                subtitle: 'تحكم كامل بالتطبيق',
                iconColor: const Color(0xFF475569),
                onTap: () => onOpen('settings'),
              ),
              _SectionMenuCard(
                svg: 'icon-finix',
                icon: Icons.graphic_eq_rounded,
                title: 'فينكس',
                subtitle: 'المساعد الصوتي',
                iconColor: const Color(0xFFEA580C),
                onTap: () => onOpen('phoenix'),
              ),
              _SectionMenuCard(
                icon: Icons.verified_user_rounded,
                title: 'القائمة العائلية',
                subtitle: screenMode
                    ? 'مفعّلة، اضغط للإيقاف'
                    : 'موقوفة، اضغط للتفعيل',
                iconColor: const Color(0xFF0E8F68),
                onTap: () async {
                  HapticFeedback.mediumImpact();
                  await safeCall(() => RelayApi.screenMode(!screenMode), false);
                  onChanged();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SyncBannerCard(
            onTap: () {
              HapticFeedback.lightImpact();
              onChanged();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('جاري تحديث ومزامنة البيانات…')),
              );
            },
          ),
          const SizedBox(height: 18),
          const _AccentSectionHeader(title: 'اختصارات'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.3,
            children: [
              _ShortcutPillCard(
                icon: Icons.notifications_active_rounded,
                title: 'تجربة المنبه',
                subtitle: 'نبهني الآن',
                accent: const Color(0xFF16A34A),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  try {
                    await RelayApi.alarm();
                  } catch (_) {}
                },
              ),
              _ShortcutPillCard(
                icon: Icons.volume_off_rounded,
                title: 'إيقاف الصوت',
                subtitle: 'يمكن إيقافه',
                accent: const Color(0xFFEA580C),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  try {
                    await RelayApi.stopAll();
                  } catch (_) {}
                },
              ),
              _ShortcutPillCard(
                icon: Icons.graphic_eq_rounded,
                title: 'جرب الصوت',
                subtitle: 'أمر المساعد',
                accent: const Color(0xFF9333EA),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  try {
                    await RelayApi.say('أهلاً، أنا فنك وجاهز لمساعدتك');
                  } catch (_) {}
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({
    required this.steps,
    required this.meters,
    required this.kcal,
    required this.onTap,
  });

  final int steps;
  final int meters;
  final int kcal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: StepsGoal.notifier,
        builder: (context, goal, _) => _card(context, goal),
      );

  Widget _card(BuildContext context, int goal) {
    final p = context.palette;
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                    value: (steps / goal).clamp(0.0, 1.0),
                    strokeWidth: 8,
                    backgroundColor: p.mintSoft,
                    valueColor: AlwaysStoppedAnimation(p.emeraldGlow),
                  ),
                ),
                Icon(Icons.directions_walk_rounded, color: p.emerald, size: 30),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'الخطوات اليوم',
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.check_circle_rounded,
                      color: p.emerald,
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$steps',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                    height: 1.1,
                  ),
                ),
                Text(
                  'من $goal خطوة',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  '$meters متر  ·  $kcal سعرة',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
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
              Text(
                'أهلاً فيك',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'مساحة واحدة لوصولك واتصالك مع فنك',
                style: TextStyle(
                  fontSize: 12.5,
                  color: p.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: onToggleTheme,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                'INSTINCT / RELAY',
                style: TextStyle(
                  fontSize: 11.5,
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

class _HeroBannerCard extends StatelessWidget {
  const _HeroBannerCard({
    required this.onStartTap,
    required this.points,
    required this.onPetTap,
  });

  final VoidCallback onStartTap;
  final int points;
  final VoidCallback onPetTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: p.heroStart.withValues(alpha: p.isDark ? 0.45 : 0.24),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: CustomPaint(
              painter: _HeroWavePainter(
                start: p.heroStart,
                mid: p.heroMid,
                end: p.heroEnd,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 140, 16),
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
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('✨', style: TextStyle(fontSize: 11)),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'مساعدك الشخصي',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Color(0xFFE5F6EE),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'كل يومك',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                      ),
                    ),
                    const Text(
                      'بمكان واحد',
                      style: TextStyle(
                        color: Color(0xFF7AF0BE),
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'عاداتك، تذكيراتك، وفنك قريب منك.',
                      style: TextStyle(
                        color: Color(0xFFD5EFE3),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PressableScale(
                      onTap: onStartTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF199573),
                          borderRadius: BorderRadius.circular(
                            RelayStyle.radiusCard,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'لنبدأ معاً',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onPetTap,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'المستوى ${FanakProgression.levelOf(points)} · ${FanakProgression.titleForLevel(FanakProgression.levelOf(points))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF7AF0BE),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_left_rounded,
                            color: Color(0xFF7AF0BE),
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          end: 4,
          bottom: 0,
          top: -26,
          child: GestureDetector(
            onTap: onPetTap,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(26),
              ),
              child: Image.asset(
                'assets/images/fanak_hero.png',
                width: 146,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
      ],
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
      ..moveTo(0, size.height * 0.42)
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
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.36,
        size.height * 0.42,
        size.width * 0.72,
        size.height * 0.76,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.90,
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
    required this.onToggleService,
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
  final VoidCallback onToggleService;
  final int points;
  final VoidCallback onOpenLevels;

  @override
  State<_StatusRow> createState() => _StatusRowState();
}

class _StatusRowState extends State<_StatusRow> {
  String _link = '';

  bool get connected => widget.connected;
  bool get loading => widget.loading;
  bool get screenMode => widget.screenMode;
  int get lastOk => widget.lastOk;
  String get lastCommand => widget.lastCommand;
  String get lastError => widget.lastError;
  VoidCallback get onToggleService => widget.onToggleService;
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
    if (_link.isEmpty) return loading ? 'جاري الفحص…' : 'غير معروف';
    if (!_linked) return 'غير مربوط';
    if (!connected) return 'مربوط، الخدمة متوقفة';
    return lastCommand.isEmpty ? 'متصل، بانتظار أوامر' : 'متصل';
  }

  Color _stateColor(RelayPalette p) {
    if (_link.isEmpty) return p.muted;
    if (!_linked) return p.amber;
    if (!connected) return p.danger;
    return p.emerald;
  }

  String _lastSyncText() {
    if (loading) return 'جاري الفحص…';
    if (!_linked && _link.isNotEmpty) return 'اربطه من الإعدادات';
    if (!connected) return lastError.isNotEmpty ? lastError : 'شغّل الخدمة من الإعدادات';
    if (lastOk > 0) {
      final ago = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(lastOk),
      );
      if (ago.inSeconds < 60) return 'آخر تواصل منذ ${ago.inSeconds} ثانية';
      if (ago.inMinutes < 60) return 'آخر تواصل منذ ${ago.inMinutes} دقيقة';
      return 'آخر تواصل منذ ${ago.inHours} ساعة';
    }
    return lastError.isNotEmpty ? lastError : 'بانتظار أول أمر';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SurfaceCard(
              radius: RelayStyle.radiusTile,
              padding: const EdgeInsets.all(13),
              onTap: widget.onOpenLog,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'اتصال إنستينكت',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _stateLabel(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _stateColor(p),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _lastSyncText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lastCommand.isNotEmpty
                              ? lastCommand
                              : 'ما وصل أمر جديد بعد',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.isDark
                          ? const Color(0xFF192B45)
                          : const Color(0xFFE7F1FF),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.bolt_rounded,
                      color: _linked && connected ? const Color(0xFF3B82F6) : p.muted,
                      size: 20,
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
      radius: RelayStyle.radiusTile,
      padding: const EdgeInsets.all(13),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.mintSoft,
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: FanakMascot(points: points, size: 56, animate: false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'فنك',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                Text(
                  'المستوى $level',
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: FanakProgression.progressToNext(points),
                    minHeight: 6,
                    backgroundColor: p.line,
                    valueColor: AlwaysStoppedAnimation(p.emeraldGlow),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'عرض المستويات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.emerald,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MosquePrayerCard extends StatelessWidget {
  const _MosquePrayerCard({
    required this.city,
    required this.names,
    required this.times,
  });

  final String city;
  final List<String> names;
  final List<String> times;

  static const _weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  List<({String name, String time})> _displayList() {
    final count = names.length < times.length ? names.length : times.length;
    final list = <({String name, String time})>[];
    for (var i = 0; i < count; i++) {
      if (names[i] == 'الشروق') continue;
      list.add((name: names[i], time: times[i]));
    }
    return list;
  }

  ({int index, String name, String time, int remainingMinutes})? _findNext(
    List<({String name, String time})> items,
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = _displayList();
    final next = _findNext(items);
    final now = DateTime.now();
    final weekday = _weekdays[(now.weekday - 1).clamp(0, 6)];
    final dateStr =
        '$weekday ${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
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
          colors: [p.heroStart, p.prayerBg, const Color(0xFF053328)],
        ),
        borderRadius: BorderRadius.circular(RelayStyle.radiusCard),
        boxShadow: [
          BoxShadow(
            color: p.heroStart.withValues(alpha: p.isDark ? 0.45 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(RelayStyle.radiusCard),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -6,
              top: 0,
              bottom: 34,
              child: IgnorePointer(
                child: SvgPicture.asset(
                  context.palette.isDark
                      ? 'assets/svg/mosque-night.svg'
                      : 'assets/svg/mosque-sunset.svg',
                  width: 170,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerLeft,
                  placeholderBuilder: (_) => const SizedBox(
                    width: 170,
                    child: CustomPaint(painter: _MosquePainter()),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.mosque_rounded,
                                      size: 13,
                                      color: Color(0xFFBFE4D4),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'مواقيت الصلاة · $city',
                                      style: const TextStyle(
                                        color: Color(0xFFD0ECE0),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  next?.name ?? 'الصلاة',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w900,
                                    height: 1.15,
                                  ),
                                ),
                                const Text(
                                  'التوقيت المتبقي',
                                  style: TextStyle(
                                    color: Color(0xFFC1E0D2),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 78),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  next?.time ?? '--:--',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.access_time_rounded,
                                      size: 13,
                                      color: Color(0xFFC1E0D2),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'القادمة',
                                      style: TextStyle(
                                        color: Color(0xFFC1E0D2),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: List.generate(items.length, (i) {
                          final isNext = next?.index == i;
                          return Expanded(
                            child: Container(
                              margin: EdgeInsetsDirectional.only(
                                end: i == items.length - 1 ? 0 : 6,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isNext
                                    ? const Color(0xFF159B74)
                                    : const Color(0x66062E24),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: isNext
                                      ? const Color(0xFF8EF4CA)
                                      : Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    items[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isNext
                                          ? Colors.white
                                          : const Color(0xFFC7E2D6),
                                      fontSize: 10.5,
                                      fontWeight: isNext
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    items[i].time,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: Color(0xFFC7E2D6),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '|',
                          style: TextStyle(color: Color(0x66FFFFFF)),
                        ),
                      ),
                      const Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: Color(0xFFC7E2D6),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'المتبقي من الأذان : $remH:$remM',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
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

class _DailyActivityBar extends StatelessWidget {
  const _DailyActivityBar({
    required this.completedHabits,
    required this.totalHabits,
    required this.points,
    required this.onTap,
  });

  final int completedHabits;
  final int totalHabits;
  final int points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final detail =
        'أكملت $completedHabits من $totalHabits عادات اليوم  ·  $points نقطة';

    return SurfaceCard(
      radius: RelayStyle.radiusTile,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Color(0xFF0E8F68),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'عاداتك اليوم',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(detail, style: TextStyle(fontSize: 12, color: p.muted)),
              ],
            ),
          ),
        ],
      ),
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

class _SectionMenuCard extends StatelessWidget {
  const _SectionMenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.onTap,
    this.svg,
  });

  final IconData icon;
  final String? svg;
  final String title;
  final String subtitle;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      radius: RelayStyle.radiusTile,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          if (svg != null)
            SvgPicture.asset('assets/svg/$svg.svg', width: 46, height: 46)
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: p.isDark ? 0.22 : 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: p.muted,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncBannerCard extends StatelessWidget {
  const _SyncBannerCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      radius: RelayStyle.radiusTile,
      color: p.surfaceAlt,
      borderColor: p.emerald.withValues(alpha: 0.16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.sync_rounded, color: p.emerald, size: 22),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'المزامنة',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              Text(
                'لنسخ وتحديث بياناتك من أجهزتك',
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShortcutPillCard extends StatelessWidget {
  const _ShortcutPillCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      radius: RelayStyle.radiusTile,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: p.isDark ? 0.22 : 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: p.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Simple code-drawn mosque (dome, minaret, sunset glow). Used when the PNG
/// asset is missing, and replaced by the PNG when it is present.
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
    // main hall
    canvas.drawRect(
      Rect.fromLTWH(w * 0.30, h * 0.66, w * 0.50, h * 0.34),
      body,
    );
    // dome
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
    // minaret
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
