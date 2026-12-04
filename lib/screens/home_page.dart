import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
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
    final points = (data['points'] as num?)?.toInt() ?? 0;
    final habits = data['habits'] is Map
        ? Map<String, dynamic>.from(data['habits'] as Map)
        : <String, dynamic>{};
    var completedHabits = 0;
    for (final k in const ['p', 's', 'g', 'm']) {
      if ((habits[k] as Map?)?['state'] == 1) completedHabits++;
    }
    final activeReminders = ((data['reminders'] as List?) ?? const [])
        .whereType<Map>()
        .where((r) => r['done'] != true)
        .length;

    final prayer = data['prayer'] is Map
        ? Map<String, dynamic>.from(data['prayer'] as Map)
        : <String, dynamic>{};
    final prayerNames =
        (prayer['names'] as List?)?.cast<String>() ?? const <String>[];
    final prayerTimes =
        (prayer['times'] as List?)?.cast<String>() ?? const <String>[];

    final mood = FanakProgression.inferMood(
      completedToday: completedHabits,
      totalHabits: 4,
    );
    final level = FanakProgression.levelOf(points);

    return RefreshIndicator(
      color: p.emerald,
      onRefresh: () async {
        HapticFeedback.lightImpact();
        onChanged();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          _TopBar(
            themeMode: themeMode,
            onToggleTheme: onToggleTheme,
            onRefresh: onChanged,
          ),
          const SizedBox(height: 16),
          _HeroCommandCard(
            connected: connected,
            loading: loading,
            points: points,
            level: level,
            mood: mood,
            statusText: _connectionText(data, loading),
            onToggleService: () async {
              HapticFeedback.mediumImpact();
              await RelayApi.toggleService();
              onChanged();
            },
            onTestAlarm: () async {
              HapticFeedback.selectionClick();
              try {
                await RelayApi.alarm();
              } catch (_) {}
            },
            onTapFanak: () => onOpen('habits'),
          ),
          const SizedBox(height: 16),
          if (prayerTimes.isNotEmpty) ...[
            _PrayerStripCard(
              city: prayer['city']?.toString() ?? 'مواقيت الصلاة',
              names: prayerNames,
              times: prayerTimes,
            ),
            const SizedBox(height: 22),
          ] else
            const SizedBox(height: 8),
          const SectionTitle(
            title: 'الوصول السريع',
            subtitle: 'مساحتك اليومية في متناول يدك',
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 11,
            crossAxisSpacing: 11,
            childAspectRatio: 1.48,
            children: [
              BentoTile(
                icon: Icons.chat_bubble_rounded,
                title: 'المحادثة',
                subtitle: 'تواصل مع إنستينكت',
                accent: p.emerald,
                onTap: () => onOpen('chat'),
              ),
              BentoTile(
                icon: Icons.local_fire_department_rounded,
                title: 'عادات اليوم',
                subtitle: '$points نقطة متراكمة',
                badge: '$completedHabits/4',
                accent: p.amber,
                onTap: () => onOpen('habits'),
              ),
              BentoTile(
                icon: Icons.notifications_active_rounded,
                title: 'التذكيرات',
                subtitle: activeReminders == 0
                    ? 'لا توجد مهام معلقة'
                    : '$activeReminders بانتظار التنفيذ',
                badge: activeReminders > 0 ? '$activeReminders' : null,
                accent: p.indigo,
                onTap: () => onOpen('reminders'),
              ),
              BentoTile(
                icon: Icons.auto_awesome_rounded,
                title: 'الذاكرة',
                subtitle: 'لقطاتك المشفرة محلياً',
                accent: const Color(0xFF3E8E72),
                onTap: () => onOpen('memory'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _AssistantShortcutCard(
            onAskPhoenix: RelayApi.openAssistant,
            onOpenLog: () => onOpen('log'),
          ),
        ],
      ),
    );
  }

  String _connectionText(Map<String, dynamic> value, bool loading) {
    if (loading) return 'جاري فحص حالة الاتصال بالخدمة…';
    final ts = value['lastOk'] is num ? (value['lastOk'] as num).toInt() : 0;
    if (ts > 0) {
      final ago = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(ts),
      );
      final text = ago.inMinutes < 1
          ? 'قبل لحظات'
          : ago.inMinutes < 60
          ? 'قبل ${ago.inMinutes} دقيقة'
          : 'قبل ${ago.inHours} ساعة';
      final cmd = (value['lastCommand'] ?? '').toString().trim();
      return cmd.isNotEmpty
          ? 'آخر تزامن $text · آخر أمر: $cmd'
          : 'آخر تزامن $text · جاهز لاستقبال أوامرك';
    }
    final error = value['lastError']?.toString().trim() ?? '';
    return error.isNotEmpty
        ? 'بانتظار الاتصال · $error'
        : 'الخدمة جاهزة وتعمل بهدوء في الخلفية';
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.themeMode,
    required this.onToggleTheme,
    required this.onRefresh,
  });

  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final VoidCallback onRefresh;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'صباح الخير';
    if (hour >= 12 && hour < 17) return 'طاب يومك';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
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
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Instinct Relay',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.emerald,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _greeting(),
                    style: TextStyle(
                      fontSize: 13,
                      color: p.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                'رفيقك الشخصي الذكي',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: p.ink,
                ),
              ),
            ],
          ),
        ),
        _HeaderIconButton(
          icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
          onTap: onToggleTheme,
        ),
        const SizedBox(width: 8),
        _HeaderIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'تحديث',
          onTap: onRefresh,
        ),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
          ),
          child: Icon(icon, size: 20, color: p.ink),
        ),
      ),
    );
  }
}

class _HeroCommandCard extends StatelessWidget {
  const _HeroCommandCard({
    required this.connected,
    required this.loading,
    required this.points,
    required this.level,
    required this.mood,
    required this.statusText,
    required this.onToggleService,
    required this.onTestAlarm,
    required this.onTapFanak,
  });

  final bool connected;
  final bool loading;
  final int points;
  final int level;
  final FanakMood mood;
  final String statusText;
  final VoidCallback onToggleService;
  final VoidCallback onTestAlarm;
  final VoidCallback onTapFanak;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [p.heroStart, p.heroMid, p.heroEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: p.heroEnd.withValues(alpha: p.isDark ? 0.45 : 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -36,
            left: -24,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.14),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PressableScale(
                      onTap: onTapFanak,
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Center(
                          child: FanakMascot(
                            points: points,
                            mood: mood,
                            size: 54,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'فَنَك معك',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'م$level · ${FanakProgression.titleForLevel(level)}',
                                  style: const TextStyle(
                                    color: Color(0xFFE3F5EC),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          AnimatedSwitcher(
                            duration: RelayMotion.fast,
                            child: StatusPill(
                              key: ValueKey(connected),
                              dot: true,
                              label: loading
                                  ? 'جاري التحقق…'
                                  : (connected
                                        ? 'الخدمة متصلة'
                                        : 'الخدمة متوقفة'),
                              color: connected
                                  ? const Color(0xFF9DF5C6)
                                  : const Color(0xFFFFC5B8),
                              background: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Text(
                    statusText,
                    style: const TextStyle(
                      color: Color(0xFFEAF6F0),
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: PressableScale(
                        onTap: onToggleService,
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                connected
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: p.heroEnd,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                connected ? 'إيقاف الاتصال' : 'تشغيل الاتصال',
                                style: TextStyle(
                                  color: p.heroEnd,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: PressableScale(
                        onTap: onTestAlarm,
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.notifications_active_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'تجربة المنبه',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerStripCard extends StatelessWidget {
  const _PrayerStripCard({
    required this.city,
    required this.names,
    required this.times,
  });

  final String city;
  final List<String> names;
  final List<String> times;

  _NextPrayer? _findNextPrayer() {
    final count = names.length < times.length ? names.length : times.length;
    if (count == 0) return null;
    final now = DateTime.now();
    final nowMins = now.hour * 60 + now.minute;
    for (var i = 0; i < count; i++) {
      final parts = times[i].split(':');
      if (parts.length != 2) continue;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) continue;
      final pMins = h * 60 + m;
      if (pMins > nowMins) {
        return _NextPrayer(
          index: i,
          name: names[i],
          time: times[i],
          remainingMinutes: pMins - nowMins,
        );
      }
    }
    // Otherwise tomorrow's Fajr
    final parts = times[0].split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 0;
      return _NextPrayer(
        index: 0,
        name: names[0],
        time: times[0],
        remainingMinutes: (24 * 60 - nowMins) + (h * 60 + m),
      );
    }
    return null;
  }

  String _formatRemaining(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return 'بعد $m د';
    if (m == 0) return 'بعد $h س';
    return 'بعد $h س و $m د';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = names.length < times.length ? names.length : times.length;
    final next = _findNextPrayer();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.prayerBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFF6C578).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.wb_twilight_rounded,
                  color: Color(0xFFF6C578),
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مواقيت الصلاة · $city',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    if (next != null)
                      Text(
                        'القادمة: ${next.name} (${_formatRemaining(next.remainingMinutes)})',
                        style: const TextStyle(
                          color: Color(0xFFF6C578),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.location_on_outlined,
                color: Color(0xFFAEC5BA),
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(count, (i) {
              final isNext = next?.index == i;
              return Expanded(
                child: Container(
                  margin: EdgeInsetsDirectional.only(
                    end: i == count - 1 ? 0 : 6,
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isNext
                        ? const Color(0xFFF6C578).withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: isNext
                        ? Border.all(
                            color: const Color(0xFFF6C578).withValues(alpha: 0.6),
                          )
                        : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        names[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isNext
                              ? const Color(0xFFF6C578)
                              : const Color(0xFFC0D3CA),
                          fontSize: 10.5,
                          fontWeight: isNext
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        times[i],
                        style: TextStyle(
                          color: isNext ? Colors.white : const Color(0xFFEDF5F0),
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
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
    );
  }
}

class _NextPrayer {
  const _NextPrayer({
    required this.index,
    required this.name,
    required this.time,
    required this.remainingMinutes,
  });
  final int index;
  final String name;
  final String time;
  final int remainingMinutes;
}

class _AssistantShortcutCard extends StatelessWidget {
  const _AssistantShortcutCard({
    required this.onAskPhoenix,
    required this.onOpenLog,
  });

  final VoidCallback onAskPhoenix;
  final VoidCallback onOpenLog;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onAskPhoenix();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [p.emerald, p.emeraldGlow],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.mic_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'اسأل فينكس',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'افتح المساعد الصوتي أو اسأله عن الشاشة',
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, color: p.muted),
                ],
              ),
            ),
          ),
          Divider(height: 1, indent: 74, color: p.line),
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onOpenLog();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      color: p.emerald,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سجل الأوامر',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'راجع آخر النشاطات والأوامر الواصلة',
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, color: p.muted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
