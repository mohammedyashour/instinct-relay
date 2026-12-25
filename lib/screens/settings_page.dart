import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'adhan_settings_page.dart';

import '../services/relay_api.dart';
import '../theme/app_style.dart';
import '../theme/app_theme.dart';
import '../theme/palettes.dart';
import '../theme/relay_scale.dart';
import '../theme/theme_controller.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/ui_kit.dart';

/// Settings hub: six sections, each opens on its own page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.data,
    required this.onChanged,
    required this.themeMode,
    required this.onThemeChanged,
    required this.onOpen,
  });

  final Map<String, dynamic> data;
  final VoidCallback onChanged;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<String> onOpen;

  static const _sectionColors = {
    'account': Color(0xFF0E8F68),
    'appearance': Color(0xFFC026D3),
    'notifications': Color(0xFF3B82F6),
    'prayer': Color(0xFF0F766E),
    'privacy': Color(0xFFEA580C),
    'about': Color(0xFF475569),
  };

  static const _sections = [
    (
      'account',
      Icons.person_outline_rounded,
      'الحساب',
      'الدخول والبيانات الشخصية والنماذج',
    ),
    (
      'appearance',
      Icons.palette_outlined,
      'المظهر والثيمات',
      'الوضع الفاتح والداكن وألوان التطبيق',
    ),
    (
      'notifications',
      Icons.notifications_none_rounded,
      'الإشعارات',
      'الخدمة والتركيز والمنبه والنطق',
    ),
    (
      'prayer',
      Icons.mosque_outlined,
      'الصلاة والأذان',
      'المواقيت والتنبيه والمدينة',
    ),
    (
      'privacy',
      Icons.lock_outline_rounded,
      'الخصوصية',
      'الأذونات والنسخ الاحتياطي',
    ),
    (
      'about',
      Icons.info_outline_rounded,
      'حول التطبيق',
      'الأدوات والاختبار ومعلومات عامة',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isMuslim = (data['religion']?.toString() ?? 'muslim') != 'christian';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        const PageHeader(
          title: 'الإعدادات',
          subtitle: 'تحكم بطريقة عمل التطبيق وتفضيلاتك',
          padding: EdgeInsets.fromLTRB(2, 4, 2, 14),
        ),
        _ProfileHeader(data: data, onTap: () => onOpen('account')),
        const SizedBox(height: 14),
        for (final sec in _sections)
          if (isMuslim || sec.$1 != 'prayer')
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _SettingsSectionPage(
                    section: sec.$1,
                    title: sec.$3,
                    initialData: data,
                    onChanged: onChanged,
                    onOpen: onOpen,
                  ),
                ),
              ),
              child: Row(
                children: [
                  _IconBadge(icon: sec.$2, color: _sectionColors[sec.$1]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sec.$3,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sec.$4,
                          style: TextStyle(fontSize: 12, color: p.muted),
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
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.data, required this.onTap});

  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (data['profileName']?.toString() ?? '').trim();
    final email = (data['accountEmail']?.toString() ?? '').trim();
    final points = (data['points'] as num?)?.toInt() ?? 0;
    final level = FanakProgression.levelOf(points);
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [p.heroStart, p.heroMid, p.heroEnd],
          ),
          borderRadius: BorderRadius.circular(RelayStyle.radiusCard),
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: FanakMascot(points: points, size: 62, animate: false),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isNotEmpty ? name : 'حسابك',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (email.isNotEmpty)
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFD5EFE3), fontSize: 12),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'المستوى $level · ${FanakProgression.titleForLevel(level)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF7AF0BE),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _SettingsSectionPage extends StatefulWidget {
  const _SettingsSectionPage({
    required this.section,
    required this.title,
    required this.initialData,
    required this.onChanged,
    required this.onOpen,
  });

  final String section;
  final String title;
  final Map<String, dynamic> initialData;
  final VoidCallback onChanged;
  final ValueChanged<String> onOpen;

  @override
  State<_SettingsSectionPage> createState() => _SettingsSectionPageState();
}

class _SettingsSectionPageState extends State<_SettingsSectionPage> {
  late Map<String, dynamic> _data = widget.initialData;

  static const _cities = [
    'غزة',
    'نابلس',
    'القدس',
    'الخليل',
    'رام الله',
    'عمّان',
  ];

  /// Re-reads the dashboard so switches show the saved value, and refreshes the shell.
  void _changed() {
    widget.onChanged();
    RelayApi.dashboard()
        .then((d) {
          if (mounted) setState(() => _data = d);
        })
        .catchError((_) {});
  }

  void _open(String key) {
    Navigator.of(context).pop();
    widget.onOpen(key);
  }

  List<Widget> _appearance(BuildContext context) {
    final p = context.palette;
    return [
      ListenableBuilder(
        listenable: ThemeController.instance,
        builder: (context, _) {
          final c = ThemeController.instance;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _GroupLabel(title: 'الوضع'),
              SurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    _ThemeChip(
                      label: 'تلقائي',
                      icon: Icons.brightness_auto_rounded,
                      selected: c.mode == ThemeMode.system,
                      onTap: () => c.setMode(ThemeMode.system),
                    ),
                    const SizedBox(width: 8),
                    _ThemeChip(
                      label: 'فاتح',
                      icon: Icons.light_mode_rounded,
                      selected: c.mode == ThemeMode.light,
                      onTap: () => c.setMode(ThemeMode.light),
                    ),
                    const SizedBox(width: 8),
                    _ThemeChip(
                      label: 'داكن',
                      icon: Icons.dark_mode_rounded,
                      selected: c.mode == ThemeMode.dark,
                      onTap: () => c.setMode(ThemeMode.dark),
                    ),
                  ],
                ),
              ),
              const _GroupLabel(title: 'ألوان التطبيق'),
              SurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final o in relayPaletteOptions)
                      _PaletteTile(
                        option: o,
                        selected: c.paletteId == o.id,
                        onTap: () => c.setPalette(o.id),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'الزمردي هو الافتراضي. يُحفظ اختيارك على هذا الجهاز.',
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const _GroupLabel(title: 'نمط التطبيق'),
              SurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final o in appStyleOptions)
                      _StyleTile(
                        option: o,
                        selected: c.styleId == o.id,
                        onTap: () => c.setStyle(o.id),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = _data;
    final onChanged = _changed;
    final onOpen = _open;
    final isMuslim = (data['religion']?.toString() ?? 'muslim') != 'christian';
    final profileName = data['profileName']?.toString() ?? '';
    final List<Widget> body;
    switch (widget.section) {
      case 'account':
        body = [
          const _GroupLabel(title: 'الحساب والذكاء المحلي'),
          _GroupedSettingsCard(
            children: [
              _ActionRow(
                icon: Icons.person_outline_rounded,
                title: 'تسجيل الدخول وحسابي',
                subtitle: (data['accountEmail']?.toString() ?? '').isNotEmpty
                    ? 'مسجّل: ${data['accountEmail']}'
                    : (data['accountLinked'] == true
                          ? 'الجهاز مربوط بالمساعد'
                          : 'سجّل دخول بـ Google أو البريد واربط جهازك'),
                onTap: () => onOpen(
                  (data['accountEmail']?.toString() ?? '').isNotEmpty ||
                          data['accountLinked'] == true
                      ? 'account'
                      : 'auth',
                ),
              ),
              _ActionRow(
                icon: Icons.badge_outlined,
                title: 'البيانات الشخصية والديانة',
                subtitle: profileName.isNotEmpty
                    ? '$profileName · ${isMuslim ? "مسلم" : "مسيحي"}'
                    : 'الاسم والدولة وتاريخ الميلاد والديانة',
                onTap: () => onOpen('profile_edit'),
              ),
              _ActionRow(
                icon: Icons.interests_outlined,
                title: 'الاهتمامات',
                subtitle: 'رياضة، تقنية، طبخ... لتخصيص المحتوى',
                onTap: () => onOpen('interests'),
              ),
              _ActionRow(
                icon: Icons.qr_code_2_rounded,
                title: 'ربط إنستنكت عبر QR وواتساب',
                subtitle: data['accountLinked'] == true
                    ? 'الجهاز مربوط · إصدار أو إرسال QR جديد'
                    : 'أنشئ رمز QR وأرسله لمحادثة Instinct على واتساب',
                onTap: () => onOpen('pair'),
              ),
              if (data['accountLinked'] == true) _LinkDiagCard(raw: data['linkDiag']?.toString() ?? ''),
              _ActionRow(
                icon: Icons.hub_outlined,
                title: 'النماذج والذكاء المحلي',
                subtitle:
                    'تنزيل وإدارة نماذج المحادثة والأصوات (${data['installedModelsCount'] ?? 0} مثبّت)',
                onTap: () => onOpen('models'),
              ),
            ],
          ),
        ];
      case 'appearance':
        body = _appearance(context);
      case 'notifications':
        body = [
          const _GroupLabel(title: 'الاتصال والتركيز'),
          _GroupedSettingsCard(
            children: [
              _SwitchRow(
                icon: Icons.sync_rounded,
                title: 'خدمة الاتصال بالخلفية',
                subtitle: 'استقبال الأوامر والتذكيرات',
                value: data['serviceEnabled'] == true,
                onChanged: (v) async {
                  await RelayApi.preference('service_enabled', v);
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.do_not_disturb_on_outlined,
                title: 'وضع التركيز',
                subtitle: 'كتم الإشعارات غير المستعجلة أثناء الدوام',
                value: data['focusEnabled'] == true,
                onChanged: (v) async {
                  await RelayApi.preference('focus_on', v);
                  onChanged();
                },
              ),
              _ChoiceRow(
                icon: Icons.schedule_rounded,
                title: 'فاصل فحص الأوامر',
                selected: closestChoiceIndex(data['pollMs'], const [
                  15000,
                  30000,
                  60000,
                  120000,
                ]),
                options: const ['15 ثانية', '30 ثانية', 'دقيقة', 'دقيقتان'],
                values: const [15000, 30000, 60000, 120000],
                onChanged: (v) async {
                  await RelayApi.preference('poll_ms', v);
                  onChanged();
                },
              ),
              _TimeRow(
                title: 'بداية الدوام',
                minutes: data['focusStart'] is num
                    ? (data['focusStart'] as num).toInt()
                    : 900,
                onChanged: (v) async {
                  await RelayApi.preference('focus_start', v);
                  onChanged();
                },
              ),
              _TimeRow(
                title: 'نهاية الدوام',
                minutes: data['focusEnd'] is num
                    ? (data['focusEnd'] as num).toInt()
                    : 1410,
                onChanged: (v) async {
                  await RelayApi.preference('focus_end', v);
                  onChanged();
                },
              ),
            ],
          ),
          const _GroupLabel(title: 'المنبه والصوت'),
          _GroupedSettingsCard(
            children: [
              _ChoiceRow(
                icon: Icons.alarm_outlined,
                title: 'مدة رنين المنبه',
                selected: closestChoiceIndex(data['alarmMs'], const [
                  15000,
                  30000,
                  60000,
                  120000,
                ]),
                options: const ['15 ثانية', '30 ثانية', 'دقيقة', 'دقيقتان'],
                values: const [15000, 30000, 60000, 120000],
                onChanged: (v) async {
                  await RelayApi.preference('alarm_ms', v);
                  onChanged();
                },
              ),
              _ChoiceRow(
                icon: Icons.volume_up_outlined,
                title: 'مستوى صوت المنبه',
                selected: closestChoiceIndex(data['alarmVol'], const [0, 1, 2]),
                options: const ['الأقصى', 'متوسط', 'منخفض'],
                values: const [0, 1, 2],
                onChanged: (v) async {
                  await RelayApi.preference('alarm_vol', v.toInt());
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.do_not_disturb_alt_outlined,
                title: 'احترام وضع عدم الإزعاج',
                subtitle: 'يعرض تنبيهات صامتة عند تفعيله',
                value: data['respectDnd'] == true,
                onChanged: (v) async {
                  await RelayApi.preference('respect_dnd', v);
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.record_voice_over_rounded,
                title: 'قراءة الإشعارات بصوت',
                subtitle: 'فعّل النطق العام للتنبيهات',
                value: data['speakAll'] == true,
                onChanged: (v) async {
                  await RelayApi.preference('speak_all', v);
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.notifications_outlined,
                title: 'نطق التذكيرات',
                subtitle: 'قراءة التذكيرات بصوت الجهاز',
                value: data['speakReminder'] != false,
                onChanged: (v) async {
                  await RelayApi.preference('speak_rem', v);
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.chat_outlined,
                title: 'نطق الرسائل',
                subtitle: 'قراءة رسائل إنستينكت',
                value: data['speakMessages'] != false,
                onChanged: (v) async {
                  await RelayApi.preference('speak_msg', v);
                  onChanged();
                },
              ),
              _SwitchRow(
                icon: Icons.local_fire_department_outlined,
                title: 'نطق تنبيهات العادات',
                subtitle: 'قراءة تنبيهات العادات بصوت',
                value: data['speakHabits'] != false,
                onChanged: (v) async {
                  await RelayApi.preference('speak_habit', v);
                  onChanged();
                },
              ),
              _ChoiceRow(
                icon: Icons.speed_rounded,
                title: 'سرعة الكلام',
                selected: closestChoiceIndex(data['ttsRate'], const [
                  0.75,
                  0.95,
                  1.2,
                ]),
                options: const ['بطيء', 'عادي', 'سريع'],
                values: const [0.75, 0.95, 1.2],
                onChanged: (v) async {
                  await RelayApi.preference('tts_rate', v.toDouble());
                  onChanged();
                },
              ),
              _ChoiceRow(
                icon: Icons.language_rounded,
                title: 'لغة الكلام',
                selected: data['ttsLang'] == 'en' ? 1 : 0,
                options: const ['العربية', 'English'],
                values: const [0, 1],
                onChanged: (v) async {
                  await RelayApi.preference('tts_lang', v == 0 ? 'ar' : 'en');
                  onChanged();
                },
              ),
            ],
          ),
          const _GroupLabel(title: 'العادات'),
          _GroupedSettingsCard(
            children: [
              _SwitchRow(
                icon: Icons.event_note_rounded,
                title: 'تذكير العادات المسائي',
                subtitle: 'ملخص يومي لطيف الساعة 9 مساءً',
                value: data['habitNotify'] != false,
                onChanged: (v) async {
                  await RelayApi.preference('habit_notify', v);
                  onChanged();
                },
              ),
            ],
          ),
        ];
      case 'prayer':
        body = isMuslim
            ? [
                const _GroupLabel(title: 'الصلاة'),
                _GroupedSettingsCard(
                  children: [
                    _ActionRow(
                      icon: Icons.volume_up_outlined,
                      title: 'الأذان ومنبه الفجر',
                      subtitle: 'صوت الأذان، منبه الفجر، تحدي الإيقاف',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AdhanSettingsPage(
                            data: data,
                            onChanged: onChanged,
                          ),
                        ),
                      ),
                    ),
                    _SwitchRow(
                      icon: Icons.mosque_outlined,
                      title: 'تنبيه مواقيت الصلاة',
                      subtitle: 'إشعار عند دخول الوقت',
                      value: data['prayerEnabled'] == true,
                      onChanged: (v) async {
                        await RelayApi.preference('prayer_on', v);
                        onChanged();
                      },
                    ),
                    _SwitchRow(
                      icon: Icons.record_voice_over_outlined,
                      title: 'نطق تنبيه الصلاة',
                      subtitle: 'استخدم صوت الجهاز عند دخول الوقت',
                      value: data['prayerSpeak'] == true,
                      onChanged: (v) async {
                        await RelayApi.preference('prayer_speak', v);
                        onChanged();
                      },
                    ),
                    _ChoiceRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'التنبيه قبل الصلاة',
                      selected: closestChoiceIndex(data['prayerBefore'], const [
                        0,
                        5,
                        10,
                        15,
                      ]),
                      options: const [
                        'بدون',
                        '5 دقائق',
                        '10 دقائق',
                        '15 دقيقة',
                      ],
                      values: const [0, 5, 10, 15],
                      onChanged: (v) async {
                        await RelayApi.preference('prayer_before', v);
                        onChanged();
                      },
                    ),
                    _ChoiceRow(
                      icon: Icons.location_on_outlined,
                      title: 'المدينة',
                      selected:
                          (data['city'] is num
                                  ? (data['city'] as num).toInt()
                                  : 0)
                              .clamp(0, _cities.length - 1),
                      options: _cities,
                      values: const [0, 1, 2, 3, 4, 5],
                      onChanged: (v) async {
                        await RelayApi.preference('city', v.toInt());
                        onChanged();
                      },
                    ),
                  ],
                ),
              ]
            : [
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  color: p.surfaceAlt,
                  child: Text(
                    'قسم الصلاة مخفي لأن الديانة المحفوظة في بياناتك الشخصية ليست الإسلام. يمكنك تغييرها من الحساب.',
                    style: TextStyle(color: p.muted, fontSize: 13, height: 1.4),
                  ),
                ),
              ];
      case 'privacy':
        body = [
          const _GroupLabel(title: 'النسخ الاحتياطي'),
          _BackupCard(onChanged: onChanged),
          const _GroupLabel(title: 'الأذونات'),
          _GroupedSettingsCard(
            children: [
              _ActionRow(
                icon: Icons.admin_panel_settings_outlined,
                title: 'أذونات التطبيق',
                subtitle: 'الإشعارات والمايك وجهات الاتصال',
                onTap: RelayApi.requestPermissions,
              ),
            ],
          ),
        ];
      default:
        body = [
          const _GroupLabel(title: 'أدوات النظام والاختبار'),
          _GroupedSettingsCard(
            children: [
              _SwitchRow(
                icon: Icons.picture_in_picture_alt_rounded,
                title: 'زر السؤال عن الشاشة',
                subtitle: 'زر عائم لفتح المساعد من أي تطبيق',
                value: data['screenMode'] == true,
                onChanged: (v) async {
                  await RelayApi.screenMode(v);
                  onChanged();
                },
              ),
              _ActionRow(
                icon: Icons.battery_saver_outlined,
                title: 'السماح بالعمل بالخلفية',
                subtitle: 'استثنِ التطبيق من تحسينات البطارية',
                onTap: RelayApi.batterySettings,
              ),
              _ActionRow(
                icon: Icons.phone_android_rounded,
                title: 'إعداد شاومي',
                subtitle: 'التشغيل التلقائي والبطارية على شاومي',
                onTap: () => onOpen('xiaomi'),
              ),
              _ActionRow(
                icon: Icons.fact_check_outlined,
                title: 'فحص التطبيق',
                subtitle: 'اختبر المايك والصوت والنماذج',
                onTap: () => onOpen('selftest'),
              ),
              _ActionRow(
                icon: Icons.receipt_long_outlined,
                title: 'إيصالات الأوامر',
                subtitle: 'شو نُفّذ وشو انرفض ولماذا',
                onTap: () => onOpen('receipts'),
              ),
              _ActionRow(
                icon: Icons.alarm_rounded,
                title: 'تجربة المنبه',
                subtitle: 'شغّل صوت التنبيه للاختبار',
                onTap: () async => RelayApi.alarm(),
              ),
              _ActionRow(
                icon: Icons.record_voice_over_rounded,
                title: 'تجربة الصوت',
                subtitle: 'اسمع رسالة قصيرة من التطبيق',
                onTap: () async =>
                    RelayApi.say('أهلا، هيك رح أحكيلك التنبيهات يا بطل'),
              ),
              _ActionRow(
                icon: Icons.stop_circle_outlined,
                title: 'إيقاف الأصوات',
                subtitle: 'إسكات المنبه والنطق الحالي فوراً',
                onTap: RelayApi.stopAll,
                destructive: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            color: p.surfaceAlt,
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, color: p.emerald, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ((data['appVersion'] ?? data['version'])?.toString() ?? '').isNotEmpty
                        ? 'الإصدار ${data['appVersion'] ?? data['version']}\nجميع بياناتك المحلية محفوظة على جهازك فقط.\nلعبة الشطرنج تستخدم مكتبة chess (رخصة MIT، Copyright (c) 2014 David Kopec).'
                        : 'جميع بياناتك المحلية محفوظة على جهازك فقط.\nلعبة الشطرنج تستخدم مكتبة chess (رخصة MIT، Copyright (c) 2014 David Kopec).',
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ];
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            PageHeader(
              title: widget.title,
              subtitle: 'الإعدادات',
              padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
              leading: RoundBackButton(onTap: () => Navigator.of(context).pop()),
            ),
            ...body,
          ],
        ),
      ),
    );
  }
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final RelayPaletteOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? p.mintSoft : p.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? option.preview : p.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: option.preview,
                shape: BoxShape.circle,
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              option.label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AppStyleOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? p.mintSoft : p.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? p.emerald : p.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 3 / 2,
                child: _StylePreview(styleId: option.id, dark: p.isDark),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 4),
                    child: Icon(Icons.check_circle_rounded,
                        color: p.emerald, size: 16),
                  ),
                Text(
                  option.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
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

/// Picker preview: designer thumbnails for glass/snow, a live mini-preview of
/// the nav art over the app canvas for new/classic.
class _StylePreview extends StatelessWidget {
  const _StylePreview({required this.styleId, required this.dark});

  final String styleId;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final thumb = AppStyles.pickerThumb(styleId);
    if (thumb != null) {
      return Image.asset(thumb, fit: BoxFit.cover);
    }
    final p = context.palette;
    const names = ['home', 'bell', 'chat', 'target', 'gear'];
    const svgs = [
      'nav-home',
      'nav-reminders',
      'nav-chat',
      'nav-habits',
      'nav-settings',
    ];
    final classic = !AppStyles.usesPngNavIcons(styleId);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.canvas,
        gradient: dark
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  RelayDesign.skyTop,
                  RelayDesign.skyMid,
                  RelayDesign.skyBottom,
                ],
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < names.length; i++)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: classic
                          ? SvgPicture.asset(
                              'assets/svg/${svgs[i]}.svg',
                              colorFilter: ColorFilter.mode(
                                i == 0 ? RelayDesign.green : p.muted,
                                BlendMode.srcIn,
                              ),
                            )
                          : Image.asset(
                              AppStyles.navIcon(styleId, names[i], i == 0),
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stack) =>
                                  SvgPicture.asset(
                                'assets/svg/${svgs[i]}.svg',
                                colorFilter: ColorFilter.mode(
                                  i == 0 ? RelayDesign.green : p.muted,
                                  BlendMode.srcIn,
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
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        title,
        style: TextStyle(
          color: p.emerald,
          fontWeight: FontWeight.w800,
          fontSize: 13.5,
        ),
      ),
    );
  }
}

class _GroupedSettingsCard extends StatelessWidget {
  const _GroupedSettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(height: 1, indent: 68, color: p.line),
          ],
        ],
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, this.danger = false, this.color});

  final IconData icon;
  final bool danger;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: danger
            ? p.danger.withValues(alpha: 0.12)
            : (color ?? p.emerald).withValues(alpha: p.isDark ? 0.22 : 0.13),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: danger ? p.danger : (color ?? p.emerald), size: 22),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: RelayMotion.fast,
          curve: RelayMotion.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.emerald : p.canvas,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? p.emerald : p.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                    : p.muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                      : p.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      secondary: _IconBadge(icon: icon),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: p.ink,
        ),
      ),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: p.muted)),
      value: value,
      activeThumbColor: p.isDark ? const Color(0xFF06251C) : Colors.white,
      activeTrackColor: p.emerald,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v);
      },
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.options,
    required this.values,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final int selected;
  final List<String> options;
  final List<num> values;
  final ValueChanged<num> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currentIndex = selected.clamp(0, options.length - 1).toInt();

    return InkWell(
      onTap: () async {
        HapticFeedback.selectionClick();
        final picked = await showModalBottomSheet<int>(
          context: context,
          useSafeArea: true,
          builder: (ctx) {
            final sp = ctx.palette;
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sp.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: sp.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(options.length, (i) {
                    final active = i == currentIndex;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        color: active ? sp.mintSoft : sp.canvas,
                        borderColor: active ? sp.emerald : sp.line,
                        onTap: () => Navigator.pop(ctx, i),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                options[i],
                                style: TextStyle(
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: active ? sp.emerald : sp.ink,
                                ),
                              ),
                            ),
                            if (active)
                              Icon(Icons.check_rounded, color: sp.emerald),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        );
        if (picked != null) onChanged(values[picked]);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _IconBadge(icon: icon),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: p.ink,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: p.mintSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    options[currentIndex],
                    style: TextStyle(
                      color: p.emerald,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: p.emerald,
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

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.title,
    required this.minutes,
    required this.onChanged,
  });

  final String title;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label =
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
    return InkWell(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(
            hour: (minutes ~/ 60).clamp(0, 23),
            minute: minutes % 60,
          ),
        );
        if (picked != null) onChanged(picked.hour * 60 + picked.minute);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const _IconBadge(icon: Icons.access_time_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: p.ink,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: p.mintSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: p.emerald,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _IconBadge(icon: icon, danger: destructive),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: destructive ? p.danger : p.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: p.muted, size: 20),
          ],
        ),
      ),
    );
  }
}

class _BackupCard extends StatelessWidget {
  const _BackupCard({required this.onChanged});

  final VoidCallback onChanged;

  Future<String?> _askPassword(
    BuildContext context, {
    required bool confirmation,
  }) async {
    final password = TextEditingController();
    final confirm = TextEditingController();
    String? errorText;

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final p = ctx.palette;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  confirmation ? 'تصدير نسخة مشفرة' : 'استيراد نسخة احتياطية',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  confirmation
                      ? 'استخدم كلمة سر قوية من 8 أحرف على الأقل لحماية ملف النسخة.'
                      : 'أدخل كلمة السر التي استخدمتها عند إنشاء النسخة الاحتياطية.',
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: password,
                  obscureText: true,
                  onChanged: (_) {
                    if (errorText != null) setSheet(() => errorText = null);
                  },
                  decoration: const InputDecoration(
                    hintText: 'كلمة السر',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                if (confirmation) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirm,
                    obscureText: true,
                    onChanged: (_) {
                      if (errorText != null) setSheet(() => errorText = null);
                    },
                    decoration: const InputDecoration(
                      hintText: 'تأكيد كلمة السر',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                  ),
                ],
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: TextStyle(
                      color: p.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          if (password.text.length < 8) {
                            setSheet(
                              () => errorText = 'استخدم 8 أحرف على الأقل',
                            );
                            return;
                          }
                          if (confirmation && password.text != confirm.text) {
                            setSheet(
                              () => errorText = 'كلمتا السر غير متطابقتين',
                            );
                            return;
                          }
                          Navigator.pop(ctx, password.text);
                        },
                        child: const Text('متابعة'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    password.dispose();
    confirm.dispose();
    return result;
  }

  Future<void> _run(BuildContext context, bool export) async {
    final password = await _askPassword(context, confirmation: export);
    if (password == null || !context.mounted) return;
    if (!export) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('استبدال بيانات الجهاز؟'),
          content: const Text('الاستيراد يستبدل الأقسام الموجودة في ملف النسخة بالبيانات المحفوظة فيه. التذكيرات اللي فات وقتها ما رح ترن بعد الاسترجاع.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('اختيار ملف النسخة')),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    }
    try {
      final result = export
          ? await RelayApi.exportBackup(password)
          : await RelayApi.importBackup(password);
      if (result == false || !context.mounted) return;
      if (!export && result is Map && result['ok'] == true) {
        await (await SharedPreferences.getInstance()).reload();
      }
      if (!context.mounted) return;
      final message = result is Map ? result['message'] : result;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message?.toString() ?? 'ما وصل تأكيد من الجهاز')),
      );
      if (result is Map && result['ok'] == true) onChanged();
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'تعذرت العملية')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconBadge(icon: Icons.enhanced_encryption_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نسخة احتياطية مشفرة',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'احفظ التذكيرات والعادات والذاكرة وإشارات المصحف والورد والتسبيح بملف محلي محمي بكلمة سر.',
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _run(context, true),
                  icon: const Icon(Icons.lock_outline_rounded, size: 18),
                  label: const Text('تصدير'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _run(context, false),
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('استيراد'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Link status box: plain facts about the app-to-Instinct channel (no keys, tokens or ids), so a delivery problem can be read from one screenshot.
class _LinkDiagCard extends StatelessWidget {
  const _LinkDiagCard({required this.raw});
  final String raw;

  String _ago(num ms) {
    if (ms <= 0) return 'أبداً';
    final s = (DateTime.now().millisecondsSinceEpoch - ms.toInt()) ~/ 1000;
    if (s < 90) return 'قبل $s ثانية';
    if (s < 5400) return 'قبل ${s ~/ 60} دقيقة';
    return 'قبل ${s ~/ 3600} ساعة';
  }

  @override
  Widget build(BuildContext context) {
    Map<String, dynamic> d = {};
    try {
      d = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {}
    if (d.isEmpty) return const SizedBox.shrink();
    String yn(dynamic v) => v == true ? 'نعم' : 'لا';
    final rows = <String>[
      'مربوط: ${yn(d['linked'])}',
      'آخر فحص للأوامر: ${_ago((d['lastPollAt'] ?? 0) as num)} (النتيجة: ${d['lastResult']})',
      'آخر فحص ناجح: ${_ago((d['lastOkAt'] ?? 0) as num)}',
      'عدد الفحوصات: ${d['polls']} · المؤشر: ${d['cursor']}',
      'أوامر وصلت: ${d['framesOk']} · مرفوضة (تشفير): ${d['droppedAuth']} · مرفوضة (وقت): ${d['droppedTime']}',
      'آخر أمر: ${(d['lastCmd'] ?? '').toString().isEmpty ? '—' : d['lastCmd']}',
      'خدمة الخلفية شغالة: ${yn(d['serviceRunning'])} · إشعارات الدفع مسجّلة: ${yn(d['pushRegistered'])}',
      'البطارية بدون قيود: ${yn(d['batteryUnrestricted'])} · إعادة الربط: ${(d['rekey'] ?? '').toString().isEmpty ? '—' : d['rekey']}',
    ];
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('حالة الربط', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(r, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}


