import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Today's steps, distance and calories from the data the app already collects.
class StepsPage extends StatelessWidget {
  const StepsPage({super.key, required this.data, required this.onBack});

  final Map<String, dynamic> data;
  final VoidCallback onBack;

  static const goal = 11000;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final steps = (data['steps'] as num?)?.toInt() ?? 0;
    final meters = (data['stepMeters'] as num?)?.toInt() ?? 0;
    final kcal = (data['stepKcal'] as num?)?.toInt() ?? 0;
    final ratio = (steps / goal).clamp(0.0, 1.0);
    return Column(
      children: [
        PageHeader(
          title: 'الخطوات',
          subtitle: 'نشاطك المشي اليوم',
          leading: PressableScale(
            onTap: onBack,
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
                      steps >= goal
                          ? 'حققت هدف اليوم ($goal خطوة)'
                          : 'الهدف $goal خطوة، باقي ${goal - steps}',
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Stat(icon: Icons.straighten_rounded, value: '$meters', label: 'متر'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      icon: Icons.local_fire_department_rounded,
                      value: '$kcal',
                      label: 'سعرة',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (steps == 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'ما فيه خطوات مسجلة بعد. افتح إعدادات الخطوات للتفعيل أو لمنح الإذن.',
                    style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: RelayApi.openSteps,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إعدادات الخطوات'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});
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
          Icon(icon, color: p.emerald),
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
