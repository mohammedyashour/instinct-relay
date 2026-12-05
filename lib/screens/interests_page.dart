import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/interests.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Interest picker. Used right after account setup and later from Settings.
/// Everything is optional. [onDone] runs after save or skip.
class InterestsPage extends StatefulWidget {
  const InterestsPage({super.key, required this.onDone, this.onBack});

  final VoidCallback onDone;
  final VoidCallback? onBack;

  @override
  State<InterestsPage> createState() => _InterestsPageState();
}

class _InterestsPageState extends State<InterestsPage> {
  late final Set<String> _sel = {...Interests.selected.value};
  static const _icons = {
    'sports': Icons.sports_soccer_rounded,
    'tech': Icons.memory_rounded,
    'cooking': Icons.restaurant_rounded,
    'walking': Icons.directions_walk_rounded,
    'reading': Icons.menu_book_rounded,
    'travel': Icons.flight_rounded,
    'health': Icons.favorite_rounded,
    'faith': Icons.mosque_rounded,
    'business': Icons.work_rounded,
    'learning': Icons.school_rounded,
    'art': Icons.palette_rounded,
    'family': Icons.groups_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'اهتماماتك',
          subtitle: 'نخصّص لك المحتوى والاقتراحات. كلها اختيارية',
          leading: widget.onBack != null ? RoundBackButton(onTap: widget.onBack) : null,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            children: [
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  for (final o in Interests.options)
                    _tile(p, o.$1, o.$2),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'تُحفظ مع حسابك عشان تضل معك على أي جهاز. تقدر تغيّرها من الإعدادات بأي وقت.',
                style: TextStyle(color: p.muted, fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Row(
            children: [
              TextButton(
                onPressed: () async {
                  await Interests.skip();
                  widget.onDone();
                },
                child: const Text('تخطي'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () async {
                  await Interests.save(_sel.toList());
                  widget.onDone();
                },
                child: Text(_sel.isEmpty ? 'متابعة' : 'حفظ (${_sel.length})'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(RelayPalette p, String id, String label) {
    final on = _sel.contains(id);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => on ? _sel.remove(id) : _sel.add(id));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: on ? p.mintSoft : p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? p.emerald : p.line, width: on ? 1.6 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_icons[id] ?? Icons.star_rounded, color: on ? p.emerald : p.muted, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: p.ink,
                fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
