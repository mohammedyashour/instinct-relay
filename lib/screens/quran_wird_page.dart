import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/quran_wird.dart';
import '../widgets/quran_design.dart';

String _arabic(int n) =>
    n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
String _clock(int minutes) =>
    '${_arabic(minutes ~/ 60).padLeft(2, '٠')}:${_arabic(minutes % 60).padLeft(2, '٠')}';

class QuranWirdPage extends StatefulWidget {
  const QuranWirdPage({super.key, required this.onContinue});
  final VoidCallback onContinue;
  @override
  State<QuranWirdPage> createState() => _QuranWirdPageState();
}

class _QuranWirdPageState extends State<QuranWirdPage>
    with WidgetsBindingObserver {
  QuranWird? _goal;
  QuranWirdReminder? _reminder;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    try {
      final goal = await QuranWird.read();
      QuranWirdReminder? reminder;
      try {
        reminder = await QuranWirdReminder.read();
      } on PlatformException {
        /* unavailable */
      }
      if (mounted)
        setState(() {
          _goal = goal;
          _reminder = reminder;
        });
    } catch (_) {
      _message('تعذّر فتح الورد اليومي.');
    }
  }

  void _message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _reload();
    } catch (_) {
      _message('تعذّر حفظ الإعداد. جرّب مرة تانية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeGoal() async {
    var input = _goal!.target > 0 ? '${_goal!.target}' : '';
    var pages = _goal!.pages;
    String? error;
    final choice = await showDialog<(int, bool)>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('حدّد هدفك اليومي'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('آيات')),
                  ButtonSegment(value: true, label: Text('صفحات')),
                ],
                selected: {pages},
                onSelectionChanged: (values) => update(() {
                  pages = values.single;
                  error = null;
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                onChanged: (value) => input = value,
                initialValue: input,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'العدد اليومي',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final normalized = input.trim().replaceAllMapped(
                  RegExp('[٠-٩۰-۹]'),
                  (m) {
                    final c = m[0]!.codeUnitAt(0);
                    return '${c >= 0x6f0 ? c - 0x6f0 : c - 0x660}';
                  },
                );
                final n = int.tryParse(normalized);
                if (n == null || n < 1 || n > (pages ? 604 : 6236)) {
                  update(
                    () => error = pages
                        ? 'اختر عددًا من ١ إلى ٦٠٤'
                        : 'اختر عددًا من ١ إلى ٦٢٣٦',
                  );
                  return;
                }
                Navigator.pop(dialog, (n, pages));
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (mounted && choice != null)
      await _run(() => QuranWird.goal(choice.$1, choice.$2));
  }

  Future<void> _pickTime() async {
    final previous = _reminder?.minutes;
    final time = await showTimePicker(
      context: context,
      initialTime: previous == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: previous ~/ 60, minute: previous % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      helpText: 'وقت تذكير الورد',
      cancelText: 'إلغاء',
      confirmText: 'حفظ',
      hourLabelText: 'الساعة',
      minuteLabelText: 'الدقيقة',
    );
    if (time != null && mounted)
      await _run(() async {
        await QuranWirdReminder.set(true, time.hour * 60 + time.minute);
      });
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context), goal = _goal, reminder = _reminder;
    final minutes = reminder?.minutes;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(title: const Text('الورد اليومي')),
        body: goal == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'قراءتك اليوم',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            goal.target > 0
                                ? '${_arabic(goal.count)} من ${_arabic(goal.target)} ${goal.pages ? 'صفحة' : 'آية'}'
                                : 'لسّا ما حدّدت هدفك.',
                          ),
                          if (goal.target > 0) ...[
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: (goal.count / goal.target).clamp(0, 1),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            goal.pages
                                ? 'بعد قراءة الصفحة، سجّلها من المصحف. الترقيم حسب مصحف المدينة.'
                                : 'بعد القراءة، سجّل آية أو مجموعة آيات من داخل المصحف. فتح السورة أو سماعها ما بينحسب لحاله.',
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _busy ? null : _changeGoal,
                            child: Text(
                              goal.target > 0 ? 'تعديل الهدف' : 'حدّد هدفك',
                            ),
                          ),
                          FilledButton(
                            onPressed: widget.onContinue,
                            child: const Text('افتح المصحف'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            title: const Text('تذكير الورد اليومي'),
                            subtitle: Text(
                              reminder == null
                                  ? 'التذكير مش متاح هون'
                                  : minutes == null
                                  ? 'اختار وقت التذكير'
                                  : _clock(minutes),
                            ),
                            value: reminder?.enabled ?? false,
                            onChanged: reminder == null || _busy
                                ? null
                                : (on) async {
                                    if (on) {
                                      await _pickTime();
                                    } else {
                                      await _run(() async {
                                        await QuranWirdReminder.set(
                                          false,
                                          minutes,
                                        );
                                      });
                                    }
                                  },
                          ),
                          if (reminder?.enabled == true) ...[
                            TextButton(
                              onPressed: _busy ? null : _pickTime,
                              child: const Text('تغيير وقت التذكير'),
                            ),
                            if (reminder?.canNotify == false) ...[
                              const Text(
                                'إشعارات Relay مش مسموحة. فعّلها عشان يوصلك التذكير.',
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _run(QuranWirdReminder.permissions),
                                child: const Text('فعّل الإشعارات'),
                              ),
                            ],
                            const Text(
                              'حسب توقيت التلفون. وضع توفير البطارية ممكن يأخّر الإشعار.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
