import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';
import '../widgets/ui_kit.dart';

/// One feed built from what the device already stores: reminders that came
/// due and the latest commands/activity from the log. Styled after the final
/// notifications mockup (header card, اليوم / أمس groups, icon tiles).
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

  /// "مسح الكل" hides everything up to this moment (this screen only).
  int _clearedAt = 0;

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

  // ------------------------------------------------------------- helpers

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _clock12(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${h.toString().padLeft(2, '0')}:$m ${d.hour >= 12 ? 'م' : 'ص'}';
  }

  /// "منذ 10 دقائق" style text with correct Arabic plurals.
  static String _ago(int n, String one, String two, String few, String many) {
    if (n == 1) return 'منذ $one';
    if (n == 2) return 'منذ $two';
    if (n <= 10) return 'منذ $n $few';
    return 'منذ $n $many';
  }

  static String _timeText(int ms) {
    if (ms <= 0) return 'الآن';
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final diff = now.difference(t);
    if (_sameDay(t, now)) {
      if (diff.inMinutes < 1) return 'الآن';
      if (diff.inMinutes < 60) {
        return _ago(diff.inMinutes, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة');
      }
      return _ago(diff.inHours, 'ساعة', 'ساعتين', 'ساعات', 'ساعة');
    }
    if (_sameDay(t, now.subtract(const Duration(days: 1)))) {
      return 'أمس ${_clock12(t)}';
    }
    return '${formatDateArabic(ms)} ${_clock12(t)}';
  }

  /// 0 = today, 1 = yesterday, 2 = older.
  static int _group(int ms) {
    if (ms <= 0) return 0;
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    if (_sameDay(t, now)) return 0;
    if (_sameDay(t, now.subtract(const Duration(days: 1)))) return 1;
    return 2;
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final e in _items)
        if (e.time == 0 || e.time > _clearedAt) e,
    ];
    return Column(
      children: [
        _header(context, visible.isNotEmpty),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
                  ? EmptyState(
                      icon: _failed
                          ? Icons.error_outline_rounded
                          : Icons.notifications_none_rounded,
                      title: _failed ? 'تعذّر تحميل الإشعارات' : 'لا توجد إشعارات',
                      detail: _failed
                          ? 'حاول مرة أخرى بعد قليل.'
                          : 'ستظهر هنا التذكيرات التي حان وقتها وآخر النشاطات.',
                    )
                  : RefreshIndicator(onRefresh: _load, child: _list(context, visible)),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, bool canClear) {
    return Padding(
      padding: EdgeInsets.fromLTRB(context.s(26), context.s(34), context.s(26), context.s(8)),
      child: Container(
        height: context.s(90),
        padding: EdgeInsets.symmetric(horizontal: context.s(18)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(context.s(40)),
          boxShadow: const [
            BoxShadow(color: RelayDesign.cardShadow, blurRadius: 14, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            // Start side in RTL = physical right: the back arrow.
            GestureDetector(
              onTap: widget.onBack,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: context.s(68),
                height: context.s(68),
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F7FB),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: RelayDesign.greenDark,
                  size: context.s(40),
                ),
              ),
            ),
            Expanded(
              child: Text(
                'الإشعارات',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.s(46),
                  fontWeight: FontWeight.w800,
                  color: RelayDesign.titleInk,
                ),
              ),
            ),
            GestureDetector(
              key: const Key('notif_clear_all'),
              onTap: canClear
                  ? () async {
                      setState(
                        () => _clearedAt = DateTime.now().millisecondsSinceEpoch,
                      );
                      try {
                        await RelayApi.clearLogs();
                        await RelayApi.clearFinishedReminders();
                      } catch (_) {}
                      if (mounted) _load();
                    }
                  : null,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.s(10)),
                child: Text(
                  'مسح الكل',
                  style: TextStyle(
                    fontSize: context.s(28),
                    fontWeight: FontWeight.w700,
                    color: canClear ? RelayDesign.greenDark : RelayDesign.bodyInk,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<_Entry> items) {
    const titles = ['اليوم', 'أمس', 'أقدم'];
    final children = <Widget>[];
    for (var g = 0; g < 3; g++) {
      final group = [for (final e in items) if (_group(e.time) == g) e];
      if (group.isEmpty) continue;
      children.add(
        Padding(
          padding: EdgeInsets.fromLTRB(context.s(10), context.s(22), context.s(10), context.s(10)),
          child: Text(
            titles[g],
            style: TextStyle(
              fontSize: context.s(40),
              fontWeight: FontWeight.w800,
              color: RelayDesign.titleInk,
            ),
          ),
        ),
      );
      for (final e in group) {
        children.add(_card(context, e));
        children.add(SizedBox(height: context.s(16)));
      }
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(context.s(26), 0, context.s(26), context.s(28)),
      children: children,
    );
  }

  Widget _card(BuildContext context, _Entry e) {
    final fresh = e.time > 0 &&
        DateTime.now().millisecondsSinceEpoch - e.time < const Duration(hours: 1).inMilliseconds;
    final tile = context.s(127);
    final iconAsset = e.reminder
        ? 'assets/images/design/notif_bell.png'
        : 'assets/images/design/notif_phone.png';
    final tileColor = e.reminder ? const Color(0xFFD7F3E5) : const Color(0xFFD6F0FA);
    final tileIcon = e.reminder ? RelayDesign.green : const Color(0xFF1E6FB8);
    return Container(
      key: Key('notif_card_${e.time}'),
      constraints: BoxConstraints(minHeight: context.s(146)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(context.s(36)),
        boxShadow: const [
          BoxShadow(color: RelayDesign.cardShadow, blurRadius: 12, offset: Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
              padding: EdgeInsets.fromLTRB(context.s(22), context.s(14), context.s(16), context.s(14)),
              child: Row(
                children: [
                  // First child in RTL sits on the right: the icon tile.
                  Container(
                    width: tile,
                    height: tile,
                    decoration: BoxDecoration(color: tileColor, shape: BoxShape.circle),
                    child: Padding(
                      padding: EdgeInsets.all(context.s(24)),
                      child: Image.asset(
                        iconAsset,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stack) =>
                            Icon(e.icon, color: tileIcon, size: context.s(58)),
                      ),
                    ),
                  ),
                  SizedBox(width: context.s(18)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          style: TextStyle(
                            fontSize: context.s(34),
                            height: 1.3,
                            fontWeight: FontWeight.w800,
                            color: RelayDesign.titleInk,
                          ),
                        ),
                        if (e.body.isNotEmpty)
                          Text(
                            e.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.s(26),
                              height: 1.4,
                              color: RelayDesign.bodyInk,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.s(12)),
                  Text(
                    _timeText(e.time),
                    style: TextStyle(
                      fontSize: context.s(24),
                      fontWeight: FontWeight.w600,
                      color: RelayDesign.amberText,
                    ),
                  ),
                ],
              ),
          ),
          // Green accent on the start (right) edge for items from the last hour.
          if (fresh)
            PositionedDirectional(
              key: Key('notif_accent_${e.time}'),
              start: 0,
              top: context.s(16),
              bottom: context.s(16),
              width: context.s(10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: RelayDesign.green,
                  borderRadius: BorderRadius.circular(context.s(6)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
