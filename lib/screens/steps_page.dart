import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../services/steps_goal.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Today's steps, distance and calories from the data the app already collects.
class StepsPage extends StatelessWidget {
  const StepsPage({
    super.key,
    required this.data,
    required this.onBack,
    this.onChanged,
  });

  final Map<String, dynamic> data;
  final VoidCallback onBack;
  final VoidCallback? onChanged;

  // Simple estimate shown beside the ring, 1 km is about 1,300 steps.
  static String _remaining(int steps, int goal) {
    final left = goal - steps;
    if (left <= 0) return 'ما شاء الله، حققت هدف اليوم';
    final km = (left / 1300).toStringAsFixed(1);
    return 'باقي $left خطوة، نحو $km كم';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: StepsGoal.notifier,
      builder: (context, goal, _) => _body(context, goal),
    );
  }

  Future<void> _editGoal(BuildContext context) async {
    var temp = StepsGoal.value;
    final result = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final p = ctx.palette;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('هدفك اليومي',
                      style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 17)),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: () => setS(() => temp = (temp - 500).clamp(StepsGoal.minGoal, StepsGoal.maxGoal)),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      SizedBox(
                        width: 140,
                        child: Text('$temp',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.ink, fontWeight: FontWeight.w900, fontSize: 32)),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => setS(() => temp = (temp + 500).clamp(StepsGoal.minGoal, StepsGoal.maxGoal)),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('خطوة باليوم', style: TextStyle(color: p.muted)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final v in const [3000, 5000, 8000, 10000])
                        ChoiceChip(
                          label: Text('$v'),
                          selected: temp == v,
                          onSelected: (_) => setS(() => temp = v),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, temp),
                      child: const Text('حفظ الهدف'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result != null) {
      await StepsGoal.set(result);
      onChanged?.call();
    }
  }

  Widget _body(BuildContext context, int goal) {
    final p = context.palette;
    final steps = (data['steps'] as num?)?.toInt() ?? 0;
    final meters = (data['stepMeters'] as num?)?.toInt() ?? 0;
    final kcal = (data['stepKcal'] as num?)?.toInt() ?? 0;
    final ratio = (steps / goal).clamp(0.0, 1.0);
    final hasSensor = data['stepsSensor'] as bool?;
    final permitted = data['stepsPermitted'] as bool?;
    return Column(
      children: [
        PageHeader(
          title: 'الخطوات',
          subtitle: 'نشاطك المشي اليوم',
          leading: RoundBackButton(onTap: onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 170,
                            height: 170,
                            child: CircularProgressIndicator(
                              value: ratio,
                              strokeWidth: 12,
                              backgroundColor: p.line,
                              valueColor: AlwaysStoppedAnimation(p.emerald),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$steps',
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                ),
                              ),
                              Text('خطوة', style: TextStyle(color: p.muted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'الهدف $goal خطوة',
                      style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _remaining(steps, goal),
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Stat(icon: Icons.straighten_rounded, color: const Color(0xFF3B82F6), value: '$meters', label: 'متر'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      icon: Icons.local_fire_department_rounded,
                      color: const Color(0xFFEA580C),
                      value: '$kcal',
                      label: 'سعرة',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _HistoryCard(history: data['stepsHistory'], goal: goal),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => _editGoal(context),
                icon: const Icon(Icons.flag_rounded),
                label: const Text('تعديل الهدف'),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: StepsGoal.notify,
                builder: (context, on, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: on,
                  onChanged: StepsGoal.setNotify,
                  title: Text(
                    'تذكير بالهدف',
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    'إشعار لما توصل هدفك أو ما توصله',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (hasSensor == false)
                _Note(
                  icon: Icons.sensors_off_rounded,
                  text: 'هذا الجوال ما فيه حساس خطوات، فما يقدر يعدّ الخطوات.',
                )
              else if (permitted == false) ...[
                _Note(
                  icon: Icons.directions_walk_rounded,
                  text: 'عدّاد الخطوات مطفي. فعّله ومنح إذن النشاط البدني عشان يبدأ العدّ.',
                ),
                FilledButton.icon(
                  onPressed: () async {
                    await RelayApi.requestStepsPermission();
                    onChanged?.call();
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('تفعيل عدّاد الخطوات'),
                ),
              ] else if (steps == 0)
                _Note(
                  icon: Icons.info_outline_rounded,
                  text: 'ما فيه خطوات مسجلة بعد. العدّاد يشتغل، امشِ شوي وارجع.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final Color color;
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: p.isDark ? 0.22 : 0.13),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.ink),
          ),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: p.muted)),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Day {
  _Day(this.date, this.steps);
  final DateTime date;
  final int steps;
}

/// 7 and 30 day history from the dashboard key stepsHistory
/// (list of {d: 'yyyy-MM-dd', s: int}, oldest first, today last).
class _HistoryCard extends StatefulWidget {
  const _HistoryCard({required this.history, required this.goal});
  final Object? history;
  final int goal;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  static const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  int _range = 7;

  List<_Day> get _all {
    final h = widget.history;
    if (h is! List) return const [];
    final out = <_Day>[];
    for (final e in h) {
      if (e is! Map) continue;
      final d = DateTime.tryParse(e['d']?.toString() ?? '');
      final n = (e['s'] as num?)?.toInt();
      if (d != null && n != null) out.add(_Day(d, n));
    }
    return out;
  }

  int _streak(List<_Day> all, int goal) {
    var i = all.length - 1;
    // Today may still be in progress: if it has not met the goal, start from yesterday.
    if (i >= 0 && all[i].steps < goal) i--;
    var n = 0;
    while (i >= 0 && all[i].steps >= goal) {
      n++;
      i--;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final all = _all;
    final goal = widget.goal;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('سجل الخطوات',
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              ChoiceChip(
                label: const Text('7 أيام'),
                selected: _range == 7,
                onSelected: (_) => setState(() => _range = 7),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('30 يوم'),
                selected: _range == 30,
                onSelected: (_) => setState(() => _range = 30),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (all.length <= 1)
            Text(
              'لسا ما فيه سجل. بكرا بيبلش يظهر هون يومك مع الأيام اللي قبله.',
              style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
            )
          else
            ..._content(p, all, goal),
          const SizedBox(height: 10),
          Text(
            'سجل خطواتك يُحفظ مع حسابك على Google Firebase',
            style: TextStyle(color: p.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(RelayPalette p, List<_Day> all, int goal) {
    final shown = all.length > _range ? all.sublist(all.length - _range) : all;
    final week = all.length > 7 ? all.sublist(all.length - 7) : all;
    final weekTotal = week.fold<int>(0, (a, d) => a + d.steps);
    final avg = shown.isEmpty ? 0 : (shown.fold<int>(0, (a, d) => a + d.steps) / shown.length).round();
    final met = shown.where((d) => d.steps >= goal).length;
    final streak = _streak(all, goal);
    return [
      SizedBox(
        height: 140,
        child: LayoutBuilder(
          builder: (context, c) {
            final maxV = shown.fold<int>(goal, (m, d) => d.steps > m ? d.steps : m).toDouble();
            const labelH = 18.0;
            final chartH = c.maxHeight - labelH;
            final goalY = chartH - chartH * (goal / maxV);
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: goalY,
                  child: Container(height: 1.2, color: p.amber.withValues(alpha: 0.8)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (shown[i].steps >= goal && _range == 7)
                              Icon(Icons.check_circle_rounded, size: 13, color: p.emerald),
                            Container(
                              margin: EdgeInsets.symmetric(horizontal: _range == 7 ? 5 : 1),
                              height: ((chartH - 14) * shown[i].steps / maxV).clamp(2.0, chartH),
                              decoration: BoxDecoration(
                                color: shown[i].steps >= goal
                                    ? p.emerald
                                    : p.emerald.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(_range == 7 ? 8 : 3),
                              ),
                            ),
                            SizedBox(
                              height: labelH,
                              child: Center(
                                child: Text(
                                  _range == 7
                                      ? _weekdays[shown[i].date.weekday - 1]
                                      : (i == 0 || i == shown.length - 1 || i % 7 == 0
                                          ? '${shown[i].date.day}'
                                          : ''),
                                  style: TextStyle(color: p.muted, fontSize: _range == 7 ? 9.5 : 9),
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Container(width: 14, height: 2, color: p.amber),
          const SizedBox(width: 6),
          Text('الهدف $goal', style: TextStyle(color: p.muted, fontSize: 11.5)),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          _mini(p, '$streak', 'أيام متتالية'),
          _mini(p, '$weekTotal', 'مجموع الأسبوع'),
          _mini(p, '$avg', 'المعدل اليومي'),
          _mini(p, '$met', 'أيام الهدف'),
        ],
      ),
    ];
  }

  Widget _mini(RelayPalette p, String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value, style: TextStyle(color: p.ink, fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 10.5)),
          ],
        ),
      );
}
