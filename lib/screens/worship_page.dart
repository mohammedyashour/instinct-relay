import 'package:flutter/material.dart';

import '../widgets/quran_design.dart';
import '../widgets/quran_reader_chrome.dart'
    show quranEmerald, quranEmeraldLight;

class WorshipPage extends StatelessWidget {
  const WorshipPage({
    super.key,
    required this.data,
    required this.onBack,
    required this.onOpen,
    required this.onPrayerTimes,
  });
  final Map<String, dynamic> data;
  final VoidCallback onBack, onPrayerTimes;
  final ValueChanged<String> onOpen;

  static const _prayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
  static const _routes = [
    ('quran', 'المصحف', 'القراءة والتلاوة', Icons.menu_book_rounded),
    ('adhkar', 'الأذكار', 'الصباح والمساء وأكثر', Icons.auto_awesome_rounded),
    ('tasbih', 'المسبحة', 'عدّاد الذكر', Icons.radio_button_checked_rounded),
    ('habits', 'تتبّع الصلاة', 'سجّل عادة الصلاة', Icons.fact_check_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final prayers = data['prayer'] as Map?;
    final names = prayers?['names'] as List? ?? [];
    final times = prayers?['times'] as List? ?? [];
    final prayerHabit = (data['habits'] as Map?)?['p'] as Map?;
    final status = switch (prayerHabit?['state']) {
      1 => 'سُجّلت اليوم',
      2 => 'يوم راحة مسجّل',
      0 => 'لم تُسجَّل اليوم',
      _ => 'الحالة غير متاحة',
    };
    final city = prayers?['city'] as String?;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: c.canvas,
        child: Column(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff00483a), quranEmeraldLight],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'رجوع',
                      color: Colors.white,
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'العبادات',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 23,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 48,
                      child: Icon(
                        Icons.mosque_outlined,
                        color: Color(0xffbce9db),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.paper,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: c.rule),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                'صلوات اليوم',
                                style: _font(c.ink, 19, FontWeight.w900),
                              ),
                              Text(
                                city ?? 'مواقيت الصلاة',
                                style: _font(c.secondary, 12, FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          LayoutBuilder(
                            builder: (context, limits) {
                              final scale = MediaQuery.textScalerOf(context)
                                  .scale(13);
                              final columns = scale > 17 ? 3 : 5;
                              final width =
                                  (limits.maxWidth - (columns - 1) * 5) /
                                  columns;
                              return Wrap(
                                spacing: 5,
                                runSpacing: 6,
                                children: [
                                  for (final name in _prayers)
                                    Builder(
                                      builder: (_) {
                                        final i = names.indexOf(name);
                                        final time = i >= 0 && i < times.length
                                            ? times[i].toString()
                                            : '—';
                                        return SizedBox(
                                          width: width,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: c.canvas,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                    vertical: 5,
                                                  ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    name,
                                                    textAlign: TextAlign.center,
                                                    style: _font(
                                                      c.secondary,
                                                      11,
                                                      FontWeight.w700,
                                                    ),
                                                  ),
                                                  Text(
                                                    time,
                                                    textDirection:
                                                        TextDirection.ltr,
                                                    style: _font(
                                                      c.ink,
                                                      13,
                                                      FontWeight.w900,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Divider(height: 1, color: c.rule),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 5,
                            children: [
                              Text(
                                'الصلاة بوقتها',
                                style: _font(c.ink, 13, FontWeight.w800),
                              ),
                              Text(
                                status,
                                style: _font(
                                  prayerHabit?['state'] == 1
                                      ? (c.palette.isDark
                                            ? const Color(0xff9cdfc7)
                                            : quranEmerald)
                                      : c.secondary,
                                  12,
                                  FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: onPrayerTimes,
                              icon: const Icon(
                                Icons.access_time_rounded,
                                size: 18,
                              ),
                              label: Text(
                                'عرض المواقيت',
                                style: _font(c.ink, 12, FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'أقسام العبادات',
                    style: _font(c.ink, 16, FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  for (final route in _routes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Material(
                        color: c.paper,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                          side: BorderSide(color: c.rule),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          leading: SizedBox.square(
                            dimension: 40,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: c.badge,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(route.$4, color: c.ink, size: 21),
                            ),
                          ),
                          title: Text(
                            route.$2,
                            style: _font(c.ink, 15, FontWeight.w900),
                          ),
                          subtitle: Text(
                            route.$3,
                            style: _font(c.secondary, 11, FontWeight.w700),
                          ),
                          trailing: Icon(
                            Icons.chevron_left_rounded,
                            color: c.secondary,
                          ),
                          onTap: () => onOpen(route.$1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _font(Color color, double size, FontWeight weight) => TextStyle(
  fontFamily: 'Cairo',
  color: color,
  fontSize: size,
  fontWeight: weight,
);
