import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

enum SelfTestLevel { ok, warn, fail }

class SelfTestResult {
  const SelfTestResult(this.id, this.title, this.level, this.note);
  final String id;
  final String title;
  final SelfTestLevel level;
  final String note;
}

typedef SelfTestSource = Future<List<SelfTestResult>> Function();

/// Fallback source built only from systemInfo() fields that already exist.
/// Missing fields are reported as "unknown" (warn), never as ok.
Future<List<SelfTestResult>> systemInfoSelfTest() async {
  final d = await RelayApi.systemInfo();
  SelfTestResult chk(
    String id,
    String title,
    String key,
    String okNote,
    String badNote,
  ) {
    final v = d[key];
    if (v == null)
      return SelfTestResult(
        id,
        title,
        SelfTestLevel.warn,
        'غير معروف (الجهاز ما أرجع هذه المعلومة)',
      );
    return v == true
        ? SelfTestResult(id, title, SelfTestLevel.ok, okNote)
        : SelfTestResult(id, title, SelfTestLevel.fail, badNote);
  }

  return [
    chk('service', 'خدمة الخلفية', 'serviceRunning', 'شغالة', 'متوقفة'),
    chk(
      'battery',
      'البطارية بدون قيود',
      'batteryUnrestricted',
      'مضبوطة',
      'فيها قيود، ممكن توقف الأوامر',
    ),
    chk('push', 'إشعارات الدفع', 'pushRegistered', 'مسجّلة', 'غير مسجّلة'),
    chk('linked', 'الربط', 'linked', 'مربوط', 'غير مربوط'),
  ];
}

/// Parses the future native 'selfTest' contract: [{id, title?, ok, warn?, note}].
List<SelfTestResult> parseSelfTest(Object? raw) {
  if (raw is! List) return const [];
  final out = <SelfTestResult>[];
  for (final e in raw) {
    if (e is! Map) continue;
    final id = e['id']?.toString() ?? '';
    if (id.isEmpty) continue;
    final lvl = e['ok'] == true
        ? (e['warn'] == true ? SelfTestLevel.warn : SelfTestLevel.ok)
        : SelfTestLevel.fail;
    out.add(
      SelfTestResult(
        id,
        (e['title'] ?? id).toString(),
        lvl,
        (e['note'] ?? '').toString(),
      ),
    );
  }
  return out;
}

class SelfTestPage extends StatefulWidget {
  const SelfTestPage({super.key, required this.onBack, this.source});
  final VoidCallback onBack;
  final SelfTestSource? source;

  @override
  State<SelfTestPage> createState() => _SelfTestPageState();
}

class _SelfTestPageState extends State<SelfTestPage> {
  List<SelfTestResult>? _res;
  bool _busy = false;
  String? _err;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await (widget.source ?? systemInfoSelfTest)();
      if (mounted) setState(() => _res = r);
    } catch (_) {
      if (mounted) setState(() => _err = 'تعذّر تشغيل الفحص');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final res = _res;
    final bad = res?.where((e) => e.level == SelfTestLevel.fail).length ?? 0;
    final warn = res?.where((e) => e.level == SelfTestLevel.warn).length ?? 0;
    return Column(
      children: [
        PageHeader(
          title: 'فحص ذاتي',
          subtitle: 'تأكد إن كل شي جاهز',
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              FilledButton.icon(
                key: const Key('st_run'),
                onPressed: _busy ? null : _run,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.health_and_safety_outlined),
                label: Text(_busy ? 'جاري الفحص...' : 'شغّل الفحص'),
              ),
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_err!, style: TextStyle(color: p.danger)),
                ),
              if (res != null) ...[
                const SizedBox(height: 12),
                Text(
                  res.isEmpty
                      ? 'ما رجعت نتائج'
                      : bad == 0 && warn == 0
                      ? 'كل الفحوصات سليمة'
                      : '$bad فشل · $warn تحذير',
                  key: const Key('st_summary'),
                  style: TextStyle(
                    color: bad > 0
                        ? p.danger
                        : (warn > 0 ? p.amber : p.emerald),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final r in res) _row(p, r),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(RelayPalette p, SelfTestResult r) {
    final (ic, c) = switch (r.level) {
      SelfTestLevel.ok => (Icons.check_circle_rounded, p.emerald),
      SelfTestLevel.warn => (Icons.warning_amber_rounded, p.amber),
      SelfTestLevel.fail => (Icons.error_outline_rounded, p.danger),
    };
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(ic, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.title,
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                ),
                if (r.note.isNotEmpty)
                  Text(r.note, style: TextStyle(color: p.muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
