import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Settings > Prayer > Adhan and Fajr alarm. Values come from the dashboard
/// map and are written back with RelayApi.preference(key, value).
class AdhanSettingsPage extends StatefulWidget {
  const AdhanSettingsPage({super.key, required this.data, required this.onChanged});

  final Map<String, dynamic> data;
  final VoidCallback onChanged;

  @override
  State<AdhanSettingsPage> createState() => _AdhanSettingsPageState();
}

class _AdhanSettingsPageState extends State<AdhanSettingsPage> {
  static const _prayerLabels = {
    0: 'الفجر',
    2: 'الظهر',
    3: 'العصر',
    4: 'المغرب',
    5: 'العشاء',
  };
  static const _offsets = [0, 5, 10, 15, 30, 60];
  static const _challenges = [
    ('none', 'بدون تحدي', 'يتوقف المنبه بضغطة زر.', Icons.alarm_off_rounded),
    ('math', 'مسألة حسابية', 'حل مسألة حساب بسيطة لإيقاف المنبه.', Icons.calculate_rounded),
    ('shake', 'هز الجوال', 'هز الجوال عدد من المرات حتى يسكت.', Icons.vibration_rounded),
    ('swipe', 'السحب', 'اسحب من اليمين لليسار عدة مرات.', Icons.swipe_left_rounded),
    ('sudoku', 'سودوكو مصغّرة', 'أكمل شبكة ٤ × ٤ بالأرقام من ١ إلى ٤.', Icons.grid_view_rounded),
    ('phrase', 'كتابة جملة', 'اكتب جملة تظهر على الشاشة بدون أخطاء.', Icons.keyboard_rounded),
    ('steps', 'امشِ خطوات', 'امشِ عدد خطوات محدد، يحتاج إذن النشاط البدني.', Icons.directions_walk_rounded),
    ('sequence', 'ترتيب الأرقام', 'اضغط الأرقام بالترتيب الصحيح.', Icons.pin_rounded),
  ];
  static const _levels = [('easy', 'سهل'), ('medium', 'متوسط'), ('hard', 'صعب')];
  static const _preOptions = [0, 5, 10, 15, 30];
  static const _afterOptions = [10, 15, 20, 30, 45, 60];

  late bool _adhanOn;
  late Set<int> _prayers;
  late String _voice;
  late String _customName;
  late bool _fajrOn;
  late int _offset;
  late String _challenge;
  late String _level;
  late bool _rhythmOn;
  late int _rhythmPre;
  late Map<int, int> _rhythmAfter;
  late bool _flipSilence;

  bool? _exactAllowed;
  String? _nextAlarm;
  String? _previewing;
  String? _note;
  Map<String, dynamic> _screen = {};
  String? _diag;

  @override
  void initState() {
    super.initState();
    _seed();
    _loadExtra();
  }

  void _seed() {
    final d = widget.data;
    _adhanOn = d['adhanOn'] == true;
    final csv = d['adhanPrayers']?.toString() ?? '0,2,3,4,5';
    _prayers = {
      for (final s in csv.split(','))
        if (int.tryParse(s.trim()) != null && _prayerLabels.containsKey(int.parse(s.trim())))
          int.parse(s.trim()),
    };
    _voice = d['adhanVoice']?.toString() ?? 'cc0';
    if (!const ['cc0', 'cairo', 'marrakech', 'mecca', 'madinah', 'alert', 'custom'].contains(_voice)) _voice = 'cc0';
    _customName = d['adhanCustomName']?.toString() ?? '';
    _fajrOn = d['fajrAlarmOn'] == true;
    _offset = ((d['fajrOffsetMin'] as num?)?.toInt() ?? 0).clamp(0, 60);
    _challenge = d['alarmChallenge']?.toString() ?? 'none';
    if (!_challenges.any((c) => c.$1 == _challenge)) _challenge = 'none';
    _level = d['challengeLevel']?.toString() ?? 'easy';
    if (!_levels.any((l) => l.$1 == _level)) _level = 'easy';
    _rhythmOn = d['adhanRhythmOn'] == true;
    _rhythmPre = (d['adhanRhythmPre'] as num?)?.toInt() ?? 10;
    if (!_preOptions.contains(_rhythmPre)) _rhythmPre = 10;
    _rhythmAfter = _parseAfter(d['adhanRhythmAfter']?.toString());
    _flipSilence = d['adhanFlipSilence'] != false;
  }

  static Map<int, int> _parseAfter(String? csv) {
    final out = <int, int>{};
    for (final part in (csv ?? '').split(',')) {
      final bits = part.trim().split(':');
      if (bits.length != 2) continue;
      final idx = int.tryParse(bits[0].trim());
      final mins = int.tryParse(bits[1].trim());
      if (idx != null &&
          mins != null &&
          _prayerLabels.containsKey(idx) &&
          mins >= 1 &&
          mins <= 180) {
        out[idx] = mins;
      }
    }
    if (out.isEmpty) out[4] = 20;
    return out;
  }

  String _afterCsv() {
    final keys = _rhythmAfter.keys.toList()..sort();
    return keys.map((k) => '$k:${_rhythmAfter[k]}').join(',');
  }

  Future<void> _loadExtra() async {
    try {
      final sc = await RelayApi.alarmScreenState();
      if (mounted) setState(() => _screen = sc);
    } catch (_) {}
    try {
      final st = await RelayApi.exactAlarmStatus();
      if (mounted) setState(() => _exactAllowed = (st as Map?)?['allowed'] != false);
    } catch (_) {}
    try {
      final r = await RelayApi.nextAlarms();
      final items = (r as Map?)?['items'];
      if (items is List && items.isNotEmpty) {
        final first = items.first as Map;
        final at = DateTime.fromMillisecondsSinceEpoch((first['atMillis'] as num).toInt());
        final hh = at.hour.toString().padLeft(2, '0');
        final mm = at.minute.toString().padLeft(2, '0');
        if (mounted) setState(() => _nextAlarm = '${first['label']} $hh:$mm');
      } else if (mounted) {
        setState(() => _nextAlarm = null);
      }
    } catch (_) {}
  }

  Future<void> _set(String key, Object value) async {
    try {
      await RelayApi.preference(key, value);
    } catch (_) {}
    widget.onChanged();
    _loadExtra();
  }

  @override
  void dispose() {
    if (_previewing != null) {
      RelayApi.adhanStopPreview();
    }
    super.dispose();
  }

  Future<void> _togglePreview(String voice) async {
    HapticFeedback.selectionClick();
    if (_previewing == voice) {
      await RelayApi.adhanStopPreview();
      if (mounted) setState(() => _previewing = null);
      return;
    }
    if (_previewing != null) await RelayApi.adhanStopPreview();
    final ok = await RelayApi.adhanPreview(voice);
    if (!mounted) return;
    setState(() {
      _previewing = ok == true ? voice : null;
      _note = ok == true ? null : 'تعذر تشغيل المعاينة.';
    });
  }

  Future<void> _pickFile() async {
    final r = await RelayApi.pickAdhanFile();
    final m = r as Map?;
    if (!mounted) return;
    if (m?['ok'] == true) {
      setState(() {
        _customName = m?['name']?.toString() ?? '';
        _voice = 'custom';
        _note = null;
      });
      await _set('adhanVoice', 'custom');
    } else {
      final err = m?['error']?.toString() ?? '';
      if (err.isNotEmpty) setState(() => _note = err);
    }
  }

  Future<void> _fixScreen() async {
    await RelayApi.alarmScreenFix();
    await Future<void>.delayed(const Duration(seconds: 1));
    _loadExtra();
  }

  Future<void> _runDiag() async {
    try {
      final d = await RelayApi.adhanDiagnose();
      final vol = '${d['alarmVol']}/${d['alarmMax']}';
      final lines = <String>[
        'صوت المنبه: $vol${(d['alarmVol'] ?? 0) == 0 ? ' (صفر! سيُرفع تلقائياً وقت الأذان)' : ''}',
        'ملف الصوت: ${d['assetOk'] == true ? 'يفتح' : 'لا يفتح ${d['assetErr'] ?? ''}'}',
        if (d['respectDnd'] == true && d['dndFilter'] != null && d['dndFilter'] != 1) 'عدم الإزعاج شغّال وإعداد احترامه مفعّل: الأذان سيبقى صامتاً',
        if (d['notificationsEnabled'] == false) 'الإشعارات مغلقة للتطبيق',
        'الشاشة الكاملة: ${d['fullScreenIntent'] == true ? 'مسموحة' : 'غير مسموحة'}',
        'النوافذ فوق التطبيقات: ${d['overlays'] == true ? 'مسموحة' : 'غير مسموحة'}',
        if ('${d['lastError'] ?? ''}'.isNotEmpty) 'آخر خطأ: ${d['lastError']}',
      ];
      if (mounted) setState(() => _diag = lines.join('\n'));
    } catch (e) {
      if (mounted) setState(() => _diag = 'تعذّر الفحص');
    }
  }

  Widget _screenCard(RelayPalette p) {
    final ok = _screen['ok'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded, color: ok ? p.emerald : p.amber),
                const SizedBox(width: 8),
                Expanded(child: Text(ok ? 'شاشة الأذان الكاملة مفعّلة' : 'شاشة الأذان الكاملة تحتاج إذن', style: _t(p, 14, FontWeight.w800))),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!ok) FilledButton(onPressed: _fixScreen, child: const Text('فتح إعدادات الإذن')),
                OutlinedButton(onPressed: _runDiag, child: const Text('فحص الصوت والإذن')),
              ],
            ),
            if (_diag != null) ...[
              const SizedBox(height: 8),
              Text(_diag!, style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.6)),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _fixExact() async {
    await RelayApi.requestExactAlarm();
    await Future<void>.delayed(const Duration(seconds: 1));
    _loadExtra();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'الأذان والمنبه',
              subtitle: 'صوت الأذان ومنبه الفجر والتحدي',
              leading: RoundBackButton(onTap: () => Navigator.of(context).pop()),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                children: [
                  if (_exactAllowed == false) _exactWarning(p),
                  _screenCard(p),
                  if (_nextAlarm != null) _nextAlarmCard(p),
                  _label(p, 'الأذان'),
                  SurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _switch(p, 'تشغيل الأذان', 'يرفع الأذان عند دخول الوقت', _adhanOn, (v) {
                          setState(() => _adhanOn = v);
                          _set('adhanOn', v);
                        }),
                        const SizedBox(height: 6),
                        Text('الصلوات', style: _t(p, 13, FontWeight.w700)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in _prayerLabels.entries)
                              FilterChip(
                                label: Text(e.value),
                                selected: _prayers.contains(e.key),
                                onSelected: _adhanOn
                                    ? (on) {
                                        setState(() => on ? _prayers.add(e.key) : _prayers.remove(e.key));
                                        final list = _prayers.toList()..sort();
                                        _set('adhanPrayers', list.join(','));
                                      }
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _label(p, 'صوت الأذان'),
                  _voiceCard(p, 'cc0', 'أذان مدمج', 'تسجيل مجاني مرخّص للاستخدام', Icons.mosque_rounded),
                  _voiceCard(p, 'mecca', 'أذان المسجد الحرام', 'مكة المكرمة · CC BY 3.0 · Seyfula Islam (ويكيميديا كومنز)', Icons.mosque_rounded),
                  _voiceCard(p, 'madinah', 'أذان المسجد النبوي', 'المدينة المنورة · CC BY 3.0 · ejaz215 (Freesound)', Icons.mosque_rounded),
                  _voiceCard(p, 'cairo', 'أذان القاهرة', 'حديقة الأزهر · CC0 · AhmadAiuby (Freesound)', Icons.mosque_rounded),
                  _voiceCard(p, 'marrakech', 'أذان مراكش', 'CC0 · Redalemage (Freesound)', Icons.mosque_rounded),
                  _voiceCard(p, 'alert', 'نغمة تنبيه الجهاز', 'صوت التنبيه الافتراضي للنظام', Icons.notifications_active_rounded),
                  _voiceCard(
                    p,
                    'custom',
                    'اختر ملفاً من جوالك',
                    _customName.isEmpty ? 'لم يتم اختيار ملف' : _customName,
                    Icons.folder_open_rounded,
                  ),
                  SurfaceCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'شاشة الأذان الكاملة',
                          style: _t(p, 13, FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'على أجهزة شاومي فعّل من إعدادات التطبيق: الظهور على شاشة القفل، والنوافذ المنبثقة في الخلفية، وأوقف تقييد البطارية. وعلى أندرويد 14 فعّل الإشعارات بملء الشاشة.',
                          style: TextStyle(color: p.muted, fontSize: 12, height: 1.5),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: RelayApi.openAppSettings,
                            icon: const Icon(Icons.settings_rounded, size: 18),
                            label: const Text('فتح إعدادات التطبيق'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_note!, style: TextStyle(color: p.muted, fontSize: 12)),
                    ),
                  _label(p, 'الإيقاع اليومي'),
                  SurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _switch(p, 'تذكيرات الإيقاع', 'تنبيه قبل الأذان وتذكير بعد الصلاة', _rhythmOn, (v) {
                          setState(() => _rhythmOn = v);
                          _set('adhanRhythmOn', v);
                        }),
                        const SizedBox(height: 6),
                        Text('تذكير قبل الأذان بـ', style: _t(p, 13, FontWeight.w700)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in _preOptions)
                              ChoiceChip(
                                label: Text(m == 0 ? 'بدون' : '$m د'),
                                selected: _rhythmPre == m,
                                onSelected: _rhythmOn
                                    ? (_) {
                                        setState(() => _rhythmPre = m);
                                        _set('adhanRhythmPre', m);
                                      }
                                    : null,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('تذكير بعد الصلاة بـ', style: _t(p, 13, FontWeight.w700)),
                        const SizedBox(height: 8),
                        for (final e in _prayerLabels.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 50,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 9),
                                    child: Text(e.value, style: _t(p, 13, FontWeight.w700)),
                                  ),
                                ),
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      ChoiceChip(
                                        label: const Text('بدون'),
                                        selected: !_rhythmAfter.containsKey(e.key),
                                        onSelected: _rhythmOn
                                            ? (_) {
                                                setState(() => _rhythmAfter.remove(e.key));
                                                _set('adhanRhythmAfter', _afterCsv());
                                              }
                                            : null,
                                      ),
                                      for (final m in _afterOptions)
                                        ChoiceChip(
                                          label: Text('$m د'),
                                          selected: _rhythmAfter[e.key] == m,
                                          onSelected: _rhythmOn
                                              ? (_) {
                                                  setState(() => _rhythmAfter[e.key] = m);
                                                  _set('adhanRhythmAfter', _afterCsv());
                                                }
                                              : null,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: _switch(p, 'اقلب الجوال لإسكات الأذان', 'قلب الجوال على وجهه يوقف صوت الأذان', _flipSilence, (v) {
                      setState(() => _flipSilence = v);
                      _set('adhanFlipSilence', v);
                    }),
                  ),
                  _label(p, 'منبه الفجر'),
                  SurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _switch(p, 'منبه الفجر', 'يصحيك على الفجر', _fajrOn, (v) {
                          setState(() => _fajrOn = v);
                          _set('fajrAlarmOn', v);
                        }),
                        const SizedBox(height: 6),
                        Text('قبل وقت الفجر بـ', style: _t(p, 13, FontWeight.w700)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in _offsets)
                              ChoiceChip(
                                label: Text(m == 0 ? 'وقت الفجر' : '$m د'),
                                selected: _offset == m,
                                onSelected: _fajrOn
                                    ? (_) {
                                        setState(() => _offset = m);
                                        _set('fajrOffsetMin', m);
                                      }
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _label(p, 'تحدي إيقاف المنبه'),
                  for (final c in _challenges) _challengeTile(p, c),
                  if (_challenge != 'none') ...[
                    const SizedBox(height: 8),
                    Text('المستوى', style: _t(p, 13, FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final l in _levels)
                          ChoiceChip(
                            label: Text(l.$2),
                            selected: _level == l.$1,
                            onSelected: (_) {
                              setState(() => _level = l.$1);
                              _set('challengeLevel', l.$1);
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      HapticFeedback.mediumImpact();
                      await RelayApi.testChallengeAlarm();
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('جرّب المنبه الآن'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _t(RelayPalette p, double size, FontWeight w) =>
      TextStyle(color: p.ink, fontSize: size, fontWeight: w);

  Widget _label(RelayPalette p, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(text, style: _t(p, 14, FontWeight.w800)),
      );

  Widget _switch(RelayPalette p, String title, String sub, bool value, ValueChanged<bool> on) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: on,
      title: Text(title, style: _t(p, 14, FontWeight.w700)),
      subtitle: Text(sub, style: TextStyle(color: p.muted, fontSize: 12)),
    );
  }

  Widget _exactWarning(RelayPalette p) {
    final amber = p.amber;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: amber),
                const SizedBox(width: 8),
                Expanded(child: Text('المنبهات الدقيقة غير مسموحة', style: _t(p, 14, FontWeight.w800))),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'بدون هذا الإذن قد يتأخر الأذان ومنبه الفجر عن وقتهما.',
              style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: _fixExact, child: const Text('السماح بالمنبهات الدقيقة')),
          ],
        ),
      ),
    );
  }

  Widget _nextAlarmCard(RelayPalette p) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.alarm_rounded, color: p.emerald),
              const SizedBox(width: 10),
              Expanded(child: Text('المنبه القادم: $_nextAlarm', style: _t(p, 14, FontWeight.w800))),
            ],
          ),
        ),
      );

  Widget _voiceCard(RelayPalette p, String id, String title, String sub, IconData icon) {
    final selected = _voice == id;
    final canPlay = id != 'custom' || _customName.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: () {
          if (id == 'custom' && _customName.isEmpty) {
            _pickFile();
            return;
          }
          setState(() => _voice = id);
          _set('adhanVoice', id);
        },
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? p.emerald : p.muted),
            const SizedBox(width: 10),
            Icon(icon, color: p.emerald, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _t(p, 14, FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
                ],
              ),
            ),
            if (id == 'custom')
              IconButton(
                tooltip: 'اختيار ملف',
                onPressed: _pickFile,
                icon: Icon(Icons.upload_file_rounded, color: p.muted),
              ),
            IconButton.filledTonal(
              tooltip: _previewing == id ? 'إيقاف' : 'تشغيل',
              onPressed: canPlay ? () => _togglePreview(id) : null,
              icon: Icon(_previewing == id ? Icons.stop_rounded : Icons.play_arrow_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _challengeTile(RelayPalette p, (String, String, String, IconData) c) {
    final selected = _challenge == c.$1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _challenge = c.$1);
            _set('alarmChallenge', c.$1);
          },
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? p.emerald : p.muted),
              const SizedBox(width: 10),
              Icon(c.$4, color: p.emerald, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.$2, style: _t(p, 14, FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(c.$3, style: TextStyle(color: p.muted, fontSize: 12, height: 1.4)),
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
