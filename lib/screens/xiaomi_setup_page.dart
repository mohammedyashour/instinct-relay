import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Step-by-step guide so background commands survive on Xiaomi/HyperOS/MIUI.
/// The app cannot read Autostart state, so "done" is the user's own tick,
/// stored in memory only for this session unless [initialDone]/[onDoneChanged]
/// are wired to a preference by the host.
class XiaomiSetupPage extends StatefulWidget {
  const XiaomiSetupPage({
    super.key,
    required this.onBack,
    this.openBattery,
    this.openAppSettings,
    this.initialDone = const {},
    this.onDoneChanged,
  });

  final VoidCallback onBack;
  final Future<void> Function()? openBattery;
  final Future<void> Function()? openAppSettings;
  final Set<String> initialDone;
  final ValueChanged<Set<String>>? onDoneChanged;

  @override
  State<XiaomiSetupPage> createState() => _XiaomiSetupPageState();
}

class _Step {
  const _Step(this.id, this.icon, this.title, this.how, this.battery);
  final String id;
  final IconData icon;
  final String title;
  final String how;
  final bool battery; // true: battery settings, false: app settings
}

const xiaomiSteps = <_Step>[
  _Step(
    'autostart',
    Icons.power_settings_new_rounded,
    'التشغيل التلقائي (Autostart)',
    'الأمان ← الصلاحيات ← التشغيل التلقائي ← فعّل التطبيق. بدونه ممكن يوقف التطبيق بعد إعادة التشغيل.',
    false,
  ),
  _Step(
    'battery',
    Icons.battery_saver_outlined,
    'البطارية: بدون قيود',
    'معلومات التطبيق ← توفير البطارية ← اختر "بدون قيود".',
    true,
  ),
  _Step(
    'lock',
    Icons.lock_outline_rounded,
    'قفل التطبيق في الأحدث',
    'افتح قائمة التطبيقات الأخيرة، اسحب بطاقة التطبيق لتحت أو اضغط مطولاً، واختر القفل.',
    false,
  ),
  _Step(
    'notif',
    Icons.notifications_active_outlined,
    'الإشعارات بلا قيود',
    'معلومات التطبيق ← الإشعارات ← فعّل الكل، وفعّل "إظهار على الشاشة المقفلة".',
    false,
  ),
];

class _XiaomiSetupPageState extends State<XiaomiSetupPage> {
  late final Set<String> _done = {...widget.initialDone};

  Future<void> _open(_Step s) async {
    try {
      if (s.battery) {
        await (widget.openBattery ?? RelayApi.batterySettings)();
      } else {
        await (widget.openAppSettings ?? RelayApi.openAppSettings)();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('تعذّر فتح الإعدادات، افتحها يدوياً')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'تثبيت العمل بالخلفية',
          subtitle: 'شاومي / HyperOS / MIUI',
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                'التطبيق ما بيقدر يتحقق من هذه الإعدادات بنفسه. افتح كل خطوة، اضبطها، وعلّم "تمّت" لتتذكر.',
                style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < xiaomiSteps.length; i++)
                _card(p, i, xiaomiSteps[i]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(RelayPalette p, int i, _Step s) {
    final done = _done.contains(s.id);
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: done ? p.emerald : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(s.icon, color: p.emerald),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${i + 1}. ${s.title}',
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                ),
              ),
              if (done)
                Icon(Icons.check_circle_rounded, color: p.emerald, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            s.how,
            style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('xi_open_${s.id}'),
                  onPressed: () => _open(s),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('افتح الإعدادات'),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                key: Key('xi_done_${s.id}'),
                label: const Text('تمّت'),
                selected: done,
                onSelected: (v) {
                  setState(() => v ? _done.add(s.id) : _done.remove(s.id));
                  widget.onDoneChanged?.call({..._done});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
