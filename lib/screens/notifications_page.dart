import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// One feed built from what the device already stores: reminders that came
/// due and the latest commands/activity from the log.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _Entry {
  _Entry(this.time, this.title, this.body, this.icon, this.reminder);
  final int time;
  final String title;
  final String body;
  final IconData icon;
  final bool reminder;
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<_Entry> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final log = await RelayApi.collection('log');
      final rem = await RelayApi.collection('rem');
      final now = DateTime.now().millisecondsSinceEpoch;
      final entries = <_Entry>[
        for (final r in rem)
          if (((r['due'] as num?)?.toInt() ?? 0) > 0 &&
              ((r['due'] as num?)?.toInt() ?? 0) <= now)
            _Entry(
              (r['due'] as num).toInt(),
              r['done'] == true ? 'تذكير منتهٍ' : 'تذكير',
              r['text']?.toString() ?? '',
              Icons.notifications_active_rounded,
              true,
            ),
        for (final l in log)
          _Entry(
            (l['t'] as num?)?.toInt() ?? 0,
            l['type']?.toString() ?? 'نشاط',
            l['info']?.toString() ?? '',
            Icons.bolt_rounded,
            false,
          ),
      ]..sort((a, b) => b.time.compareTo(a.time));
      if (!mounted) return;
      setState(() {
        _items = entries;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'الإشعارات',
          subtitle: 'التذكيرات والنشاطات الأخيرة',
          leading: PressableScale(
            onTap: widget.onBack,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: p.line),
              ),
              child: Icon(Icons.arrow_forward_rounded, color: p.ink, size: 20),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? EmptyState(
                      icon: _failed
                          ? Icons.error_outline_rounded
                          : Icons.notifications_none_rounded,
                      title: _failed ? 'تعذّر تحميل الإشعارات' : 'لا توجد إشعارات',
                      detail: _failed
                          ? 'حاول مرة أخرى بعد قليل.'
                          : 'ستظهر هنا التذكيرات التي حان وقتها وآخر النشاطات.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final e = _items[i];
                          final time = e.time > 0
                              ? '${formatDateArabic(e.time)} · ${formatClock(DateTime.fromMillisecondsSinceEpoch(e.time))}'
                              : 'الآن';
                          return SurfaceCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: e.reminder ? p.amberSoft : p.mintSoft,
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    e.icon,
                                    color: e.reminder ? p.amber : p.emerald,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                          color: p.ink,
                                        ),
                                      ),
                                      if (e.body.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          e.body,
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.4,
                                            color: p.muted,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        time,
                                        style: TextStyle(fontSize: 11.5, color: p.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
