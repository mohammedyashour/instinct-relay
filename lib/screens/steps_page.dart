import 'package:flutter/material.dart';

import '../services/relay_api.dart';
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

  static const goal = 11000;

  // Simple estimate shown beside the ring, 1 km is about 1,300 steps.
  static String _remaining(int steps) {
    final left = goal - steps;
    if (left <= 0) return 'ما شاء الله، حققت هدف اليوم';
    final km = (left / 1300).toStringAsFixed(1);
    return 'باقي $left خطوة، نحو $km كم';
  }

  @override
  Widget build(BuildContext context) {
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
                      'الهدف 11,000 خطوة',
                      style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _remaining(steps),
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
              const SizedBox(height: 14),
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
