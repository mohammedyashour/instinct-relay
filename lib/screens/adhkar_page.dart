import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/adhkar_catalogue.dart';
import '../widgets/quran_design.dart';
import '../widgets/quran_reader_chrome.dart'
    show quranEmerald, quranEmeraldLight;

class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

String _ar(int n) =>
    n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();

class _AdhkarPageState extends State<AdhkarPage> {
  late Future<List<DhikrEntry>> _catalogue = loadAdhkar();
  DhikrScope _scope = DhikrScope.morning;
  final Map<String, int> _tapped = {};
  String _key(DhikrEntry e, int part) =>
      '${_scope.name}:${e.number}:${e.variant}:$part';

  Future<void> _credits() async {
    final credits = await rootBundle.loadString(
      'assets/adhkar/ATTRIBUTION.txt',
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مصدر الأذكار'),
        content: SingleChildScrollView(
          child: SelectableText(credits, textDirection: TextDirection.ltr),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: c.canvas,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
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
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'رجوع',
                    onPressed: widget.onBack,
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text(
                      'الأذكار',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Cairo',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'مصدر الأذكار',
                    onPressed: _credits,
                    color: Colors.white,
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      for (final option in [
                        (DhikrScope.morning, 'الصباح'),
                        (DhikrScope.evening, 'المساء'),
                      ]) ...[
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              textStyle: const TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w800,
                              ),
                              minimumSize: const Size(48, 48),
                              foregroundColor: _scope == option.$1
                                  ? Colors.white
                                  : c.ink,
                              backgroundColor: _scope == option.$1
                                  ? quranEmerald
                                  : c.paper,
                              side: BorderSide(
                                color: _scope == option.$1
                                    ? quranEmerald
                                    : c.rule,
                              ),
                            ),
                            onPressed: () => setState(() => _scope = option.$1),
                            child: Text(option.$2),
                          ),
                        ),
                        if (option.$1 == DhikrScope.morning)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<DhikrScope>(
                    key: ValueKey(_scope),
                    isExpanded: true,
                    initialValue:
                        _scope == DhikrScope.morning ||
                            _scope == DhikrScope.evening
                        ? null
                        : _scope,
                    hint: const Text('أقسام أخرى'),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      filled: true,
                      fillColor: c.paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    items: [
                      for (final option in [
                        (DhikrScope.prayer, 'بعد الصلاة'),
                        (DhikrScope.sleep, 'النوم'),
                        (DhikrScope.waking, 'الاستيقاظ'),
                        (DhikrScope.daily, 'خلال اليوم'),
                        (DhikrScope.home, 'المنزل'),
                        (DhikrScope.food, 'الطعام'),
                        (DhikrScope.travel, 'السفر'),
                        (DhikrScope.clothing, 'اللباس'),
                        (DhikrScope.purification, 'الخلاء والوضوء'),
                        (DhikrScope.mosque, 'المسجد'),
                        (DhikrScope.adhan, 'الأذان'),
                        (DhikrScope.inPrayer, 'داخل الصلاة'),
                        (DhikrScope.istikharah, 'الاستخارة'),
                        (DhikrScope.witr, 'الوتر'),
                        (DhikrScope.distress, 'الكرب وتيسير الأمور'),
                        (DhikrScope.protection, 'الخوف من الأذى'),
                        (DhikrScope.faith, 'الاستعاذة والاستغفار'),
                        (DhikrScope.family, 'المولود والأطفال'),
                        (DhikrScope.illness, 'المرض والعيادة'),
                        (DhikrScope.bereavement, 'المصيبة والتعزية'),
                        (DhikrScope.funeral, 'الجنازة والقبور'),
                        (DhikrScope.weather, 'الريح والمطر'),
                        (DhikrScope.fasting, 'الهلال والصيام'),
                        (DhikrScope.social, 'المجالس والتعامل مع الناس'),
                        (DhikrScope.praise, 'الصلاة على النبي ﷺ'),
                        (DhikrScope.pilgrimage, 'الحج والعمرة'),
                        (DhikrScope.remembrance, 'الذكر والاستغفار'),
                      ])
                        DropdownMenuItem(
                          value: option.$1,
                          child: Text(option.$2),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _scope = value);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<DhikrEntry>>(
                future: _catalogue,
                builder: (context, snapshot) {
                  if (snapshot.hasError)
                    return Center(
                      child: TextButton(
                        onPressed: () =>
                            setState(() => _catalogue = loadAdhkar()),
                        child: const Text('تعذّر فتح الأذكار. إعادة المحاولة'),
                      ),
                    );
                  if (!snapshot.hasData)
                    return const Center(child: CircularProgressIndicator());
                  final entries = adhkarFor(snapshot.data!, _scope).toList();
                  return ListView.separated(
                    key: ValueKey(_scope),
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.paper,
                          borderRadius: BorderRadius.circular(19),
                          border: Border.all(color: c.rule),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'حصن المسلم • ${_ar(entry.number)}',
                                style: TextStyle(
                                  color: c.secondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (entry.variant case final variant?) ...[
                                const SizedBox(height: 5),
                                Text(
                                  variant,
                                  style: TextStyle(
                                    color: c.secondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                              if (entry.optional) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'صيغة اختيارية · ليست خطوة في ترتيب ثابت',
                                  style: TextStyle(
                                    color: c.secondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              if (entry.note case final note?) ...[
                                const SizedBox(height: 6),
                                Text(
                                  note,
                                  style: TextStyle(
                                    color: c.secondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              for (
                                var part = 0;
                                part < entry.parts.length;
                                part++
                              ) ...[
                                if (part > 0) Divider(color: c.rule),
                                _part(c, entry, part),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _part(QuranColors c, DhikrEntry entry, int partIndex) {
    final key = _key(entry, partIndex);
    final part = entry.parts[partIndex];
    final count = part.count;
    final current = _tapped[key] ?? 0;
    final done = count != null && current >= count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        if (part.label case final label?)
          Text(
            label,
            style: TextStyle(color: c.secondary, fontWeight: FontWeight.w800),
          ),
        SelectableText(
          part.arabic,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            color: c.ink,
            fontFamily: 'AmiriQuran',
            fontSize: 26,
            height: 1.75,
          ),
        ),
        if (count != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    textStyle: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w800,
                    ),
                    backgroundColor: quranEmerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: done
                      ? null
                      : () => setState(() => _tapped[key] = current + 1),
                  icon: Icon(done ? Icons.check_rounded : Icons.add_rounded),
                  label: Text(
                    done ? 'اكتمل التكرار' : '${_ar(current)} من ${_ar(count)}',
                  ),
                ),
                if (current > 0)
                  IconButton(
                    tooltip: 'تراجع عن عدّة',
                    onPressed: () => setState(() => _tapped[key] = current - 1),
                    icon: const Icon(Icons.undo_rounded),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
