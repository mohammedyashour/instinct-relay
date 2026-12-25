import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../services/safe_call.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'reminder_health_page.dart';

enum _ReminderFilter { all, pending, done }

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key, required this.onChanged});

  final VoidCallback onChanged;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  List<Map<String, dynamic>> _items = [];
  _ReminderFilter _filter = _ReminderFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await safeCall(
      () => RelayApi.collection('rem'),
      List<Map<String, dynamic>>.from(_items),
    );
    if (mounted) setState(() => _items = values);
  }

  static String _id(Map<String, dynamic> m) =>
      m['id'] != null ? 'id:${m['id']}' : '${m['text']}|${m['due']}';

  /// Re-reads the native list, applies one change to it, and saves. This
  /// keeps reminders created elsewhere (voice, WhatsApp) instead of
  /// overwriting them with this page's stale copy.
  Future<void> _mutate(
    void Function(List<Map<String, dynamic>> fresh) apply,
  ) async {
    final fresh = await safeCall(
      () => RelayApi.collection('rem'),
      List<Map<String, dynamic>>.from(_items),
    );
    apply(fresh);
    await safeCall(() => RelayApi.saveCollection('rem', fresh), null);
    if (mounted) setState(() => _items = fresh);
  }

  Future<void> _toggleDone(Map<String, dynamic> target) async {
    HapticFeedback.selectionClick();
    final key = _id(target);
    final wantDone = !(target['done'] == true);
    await _mutate((fresh) {
      final idx = fresh.indexWhere((m) => _id(m) == key);
      if (idx < 0) return;
      fresh[idx] = {...fresh[idx], 'done': wantDone};
    });
    widget.onChanged();
  }

  Future<void> _deleteItem(Map<String, dynamic> target) async {
    HapticFeedback.lightImpact();
    final key = _id(target);
    await _mutate((fresh) => fresh.removeWhere((m) => _id(m) == key));
    widget.onChanged();
  }

  Future<void> _add() async {
    final text = TextEditingController();
    final now = DateTime.now();
    var due = now.add(const Duration(hours: 1));
    due = DateTime(due.year, due.month, due.day, due.hour, due.minute);

    final accepted = await showModalBottomSheet<bool>(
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
                  'تذكير جديد',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: text,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'شو بدك تتذكر؟',
                    prefixIcon: Icon(Icons.edit_note_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'اختيار سريع للوقت',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _QuickTimeChip(
                      label: 'بعد ساعة',
                      onTap: () {
                        final t = DateTime.now().add(const Duration(hours: 1));
                        setSheet(() => due = t);
                      },
                    ),
                    _QuickTimeChip(
                      label: 'الليلة 8:00 م',
                      onTap: () {
                        final n = DateTime.now();
                        var t = DateTime(n.year, n.month, n.day, 20, 0);
                        if (t.isBefore(n)) t = t.add(const Duration(days: 1));
                        setSheet(() => due = t);
                      },
                    ),
                    _QuickTimeChip(
                      label: 'غداً 9:00 ص',
                      onTap: () {
                        final n = DateTime.now().add(const Duration(days: 1));
                        setSheet(
                          () => due = DateTime(n.year, n.month, n.day, 9, 0),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  color: p.canvas,
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, color: p.emerald, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${formatDateArabic(due.millisecondsSinceEpoch)} · ${formatClock(due)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 365)),
                            initialDate: due,
                          );
                          if (picked != null) {
                            setSheet(
                              () => due = DateTime(
                                picked.year,
                                picked.month,
                                picked.day,
                                due.hour,
                                due.minute,
                              ),
                            );
                          }
                        },
                        child: const Text('التاريخ'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: TimeOfDay.fromDateTime(due),
                          );
                          if (picked != null) {
                            setSheet(
                              () => due = DateTime(
                                due.year,
                                due.month,
                                due.day,
                                picked.hour,
                                picked.minute,
                              ),
                            );
                          }
                        },
                        child: const Text('الوقت'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('حفظ التذكير'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (accepted == true && text.text.trim().isNotEmpty) {
      HapticFeedback.mediumImpact();
      final entry = {
        'text': text.text.trim(),
        'due': due.millisecondsSinceEpoch ~/ 1000,
        'done': false,
        'mode': 'notify',
      };
      await _mutate((fresh) => fresh.add(entry));
      widget.onChanged();
    }
    text.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sorted = [..._items]
      ..sort(
        (a, b) => ((a['due'] as num?)?.toInt() ?? 0).compareTo(
          (b['due'] as num?)?.toInt() ?? 0,
        ),
      );
    final pendingCount = sorted.where((r) => r['done'] != true).length;
    final doneCount = sorted.where((r) => r['done'] == true).length;

    final visible = switch (_filter) {
      _ReminderFilter.pending =>
        sorted.where((r) => r['done'] != true).toList(),
      _ReminderFilter.done => sorted.where((r) => r['done'] == true).toList(),
      _ReminderFilter.all => sorted,
    };

    return Column(
      children: [
        PageHeader(
          title: 'التذكيرات',
          subtitle: 'أضف تذكيراتك وتابع مواعيدها',
          trailing: IconButton.filled(
            tooltip: 'أضف تذكيراً',
            onPressed: _add,
            style: IconButton.styleFrom(
              backgroundColor: p.emerald,
              foregroundColor: p.isDark
                  ? const Color(0xFF06251C)
                  : Colors.white,
              minimumSize: const Size.square(48),
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 18),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const ReminderHealthPage()),
              ),
              icon: const Icon(Icons.health_and_safety_outlined),
              label: const Text('فحص التذكيرات'),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _FilterChip(
                  label: 'الكل (${sorted.length})',
                  selected: _filter == _ReminderFilter.all,
                  onTap: () => setState(() => _filter = _ReminderFilter.all),
                ),
                _FilterChip(
                  label: 'القادمة ($pendingCount)',
                  selected: _filter == _ReminderFilter.pending,
                  onTap: () =>
                      setState(() => _filter = _ReminderFilter.pending),
                ),
                _FilterChip(
                  label: 'المنتهية ($doneCount)',
                  selected: _filter == _ReminderFilter.done,
                  onTap: () => setState(() => _filter = _ReminderFilter.done),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: _filter == _ReminderFilter.all
                      ? 'ما في تذكيرات حالياً'
                      : 'لا توجد عناصر في هذا التصنيف',
                  detail: 'أضف تذكيراً جديداً أو اطلب من إنستينكت يذكرك.',
                  action: _filter == _ReminderFilter.all
                      ? FilledButton.icon(
                          onPressed: _add,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('أضف تذكيراً'),
                        )
                      : null,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
                  itemCount: visible.length + (doneCount > 0 ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == visible.length) {
                      return Center(
                        child: TextButton.icon(
                          onPressed: () async {
                            await safeCall(() async {
                              await RelayApi.clearFinishedReminders();
                            }, null);
                            await _load();
                            widget.onChanged();
                          },
                          icon: Icon(
                            Icons.cleaning_services_outlined,
                            color: p.danger,
                            size: 18,
                          ),
                          label: Text(
                            'مسح المنتهية ($doneCount)',
                            style: TextStyle(color: p.danger),
                          ),
                        ),
                      );
                    }
                    final item = visible[index];
                    final due = (item['due'] as num?)?.toInt() ?? 0;
                    final completed = item['done'] == true;
                    final dueDate = DateTime.fromMillisecondsSinceEpoch(
                      due * 1000,
                    );
                    final overdue =
                        !completed &&
                        due > 0 &&
                        dueDate.isBefore(DateTime.now());

                    return SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => _toggleDone(item),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: completed ? p.emerald : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: completed
                                    ? p.emerald
                                    : (overdue ? p.amber : p.muted),
                                width: 1.8,
                              ),
                            ),
                            child: completed
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: p.isDark
                                        ? const Color(0xFF06251C)
                                        : Colors.white,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['text']?.toString() ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    decoration: completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: completed ? p.muted : p.ink,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    ExcludeSemantics(
                                      child: Icon(
                                        Icons.schedule_rounded,
                                        size: 13.5,
                                        color: overdue ? p.amber : p.muted,
                                      ),
                                    ),
                                    Text(
                                      '${formatDateArabic(due * 1000)} · \u2066${formatClock(dueDate)}\u2069',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: overdue ? p.amber : p.muted,
                                        fontWeight: overdue
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    if (overdue)
                                      Text(
                                        '· فات موعده',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: p.amber,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _deleteItem(item),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: p.muted,
                            ),
                            tooltip: 'حذف',
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: RelayMotion.fast,
        curve: RelayMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.emerald : p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? p.emerald : p.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                : p.muted,
          ),
        ),
      ),
    );
  }
}

class _QuickTimeChip extends StatelessWidget {
  const _QuickTimeChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.mintSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: p.emerald,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}
