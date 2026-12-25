import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../services/safe_call.dart';
import '../theme/app_theme.dart';

/// Read-only settings and timestamps, plus an opt-in notification smoke test.
class ReminderHealthPage extends StatefulWidget {
  const ReminderHealthPage({super.key});

  @override
  State<ReminderHealthPage> createState() => _ReminderHealthPageState();
}

class _ReminderHealthPageState extends State<ReminderHealthPage>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  bool _loading = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    final data = await safeCall<Map<String, dynamic>?>(
      RelayApi.reminderHealth,
      null,
    );
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _open(String kind, String fallback) async {
    final ok = await safeCall(
      () => RelayApi.reminderHealthSettings(kind),
      false,
    );
    if (!ok && mounted) _message(fallback);
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final ok = await safeCall(RelayApi.reminderTestAlert, false);
    if (!mounted) return;
    setState(() => _testing = false);
    _message(
      ok
          ? 'تحدّد موعد تجربة بعد حوالي دقيقة.'
          : 'تعذّر جدولة التجربة. افحص السماح بالإشعارات.',
    );
    await _refresh();
  }

  Widget _status(
    String title,
    String key,
    String yes,
    String no, {
    String unknown = 'غير معروف',
  }) {
    final value = _data?[key];
    final palette = context.palette;
    final tone = value == true
        ? palette.emerald
        : value == false
        ? palette.danger
        : palette.muted;
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 2, end: 2),
      leading: _glyph(
        value == true
            ? Icons.check_circle_outline_rounded
            : value == false
            ? Icons.error_outline_rounded
            : Icons.info_outline_rounded,
        tone,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        value == true
            ? yes
            : value == false
            ? no
            : unknown,
        style: TextStyle(color: tone),
      ),
    );
  }

  Widget _glyph(IconData icon, Color tone) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: tone.withValues(alpha: .12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(icon, color: tone, size: 19),
      ),
    ),
  );

  Widget _section(String title, IconData icon, List<Widget> children) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _glyph(icon, palette.emerald),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _hero() => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [Color(0xff096b54), Color(0xff073e37)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _glyph(Icons.notifications_active_outlined, Colors.white),
        const SizedBox(height: 9),
        Semantics(
          header: true,
          child: Text(
            'حالة التذكيرات على جهازك',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'هذه إعدادات الجهاز الآن. ما بتضمن وصول التنبيه، وأندرويد مش دايماً بيوضح سبب تأخّره أو غيابه.',
          style: TextStyle(color: Color(0xffdcf5eb), height: 1.55),
        ),
      ],
    ),
  );

  Widget _stamp(String title, String key) {
    final value = _data?[key];
    String date = 'لا يوجد سجل';
    if (value is int && value > 0) {
      final time = DateTime.fromMillisecondsSinceEpoch(value);
      final strings = MaterialLocalizations.of(context);
      date =
          '${strings.formatMediumDate(time)}، ${strings.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final labelStyle = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontFamily: 'Cairo');
    final outlineStyle = OutlinedButton.styleFrom(textStyle: labelStyle);
    return Scaffold(
      appBar: AppBar(
        title: const Text('فحص التذكيرات'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _refresh,
            tooltip: 'تحديث الفحص',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_loading) const LinearProgressIndicator(),
            _hero(),
            const SizedBox(height: 14),
            if (!_loading && data == null)
              const ListTile(
                title: Text('تعذّر قراءة الإعدادات. جرّب التحديث.'),
              ),
            if (data != null) ...[
              _section('الإشعارات والقنوات', Icons.notifications_none_rounded, [
                _status(
                  'إشعارات التطبيق',
                  'notifications',
                  'مسموح بها',
                  'غير مسموح بها',
                ),
                _status(
                  'قناة التذكيرات العامة',
                  'normalChannel',
                  'مفعّلة',
                  'متوقّفة',
                  unknown: 'لم تُنشأ بعد أو غير معروفة',
                ),
                _status(
                  'قناة وضع التركيز الصامت',
                  'focusChannel',
                  'مفعّلة',
                  'متوقّفة',
                  unknown: 'لم تُنشأ بعد أو غير معروفة',
                ),
                _status(
                  'قناة تذكير الورد',
                  'wirdChannel',
                  'مفعّلة',
                  'متوقّفة',
                  unknown: 'لم تُنشأ بعد أو غير معروفة',
                ),
                OutlinedButton(
                  style: outlineStyle,
                  onPressed: () => _open(
                    'notifications',
                    'افتح إعدادات الجهاز ← التطبيقات ← Relay ← الإشعارات.',
                  ),
                  child: const Text('إعدادات الإشعارات'),
                ),
              ]),
              const SizedBox(height: 12),
              _section('إعدادات أندرويد', Icons.tune_rounded, [
                if (data['exactApplicable'] == true) ...[
                  _status(
                    'المنبّهات الدقيقة',
                    'exact',
                    'مسموح بها',
                    'غير مسموح بها',
                  ),
                  const Text(
                    'هذا الإذن للمنبّهات اللي تحتاج وقت دقيق؛ تذكير الورد ما بعتمد عليه.',
                  ),
                  OutlinedButton(
                    style: outlineStyle,
                    onPressed: () => _open(
                      'exact',
                      'افتح إعدادات الجهاز ← وصول خاص للتطبيقات ← المنبّهات والتذكيرات.',
                    ),
                    child: const Text('إعدادات المنبّهات الدقيقة'),
                  ),
                ],
                _status(
                  'تحسين البطارية في أندرويد',
                  'batteryExempt',
                  'التطبيق مستثنى',
                  'التحسين مفعّل للتطبيق',
                ),
                OutlinedButton(
                  style: outlineStyle,
                  onPressed: () => _open(
                    'battery',
                    'افتح إعدادات الجهاز ← البطارية ← تحسين البطارية.',
                  ),
                  child: const Text('إعدادات تحسين البطارية'),
                ),
              ]),
              const SizedBox(height: 12),
              _section('تجربة وسجلّ الورد', Icons.history_rounded, [
                _stamp('موعد الورد المسجّل عند آخر جدولة', 'next_wird_at'),
                _stamp(
                  'آخر إشعار ورد أرسله التطبيق للنظام',
                  'last_wird_post_at',
                ),
                _stamp('آخر موعد مسجّل لتجربة الورد', 'last_test_at'),
                _stamp(
                  'آخر إشعار تجربة أرسله التطبيق للنظام',
                  'last_test_post_at',
                ),
                const Text(
                  'التجربة تستخدم نفس قناة إشعار الورد، من غير ما تغيّر وردك أو موعده. بتفحص الإشعار وفتح الصفحة، مش عمل التذكير بعد إعادة التشغيل.',
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(textStyle: labelStyle),
                  onPressed:
                      _testing ||
                          data['notifications'] != true ||
                          data['wirdChannel'] == false
                      ? null
                      : _test,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('جدول إشعار تجربة للورد'),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
