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
  String _key(DhikrEntry e) => '${_scope.name}:${e.number}';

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
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final option in [
                    (DhikrScope.morning, 'الصباح', Icons.light_mode_outlined),
                    (DhikrScope.evening, 'المساء', Icons.nights_stay_outlined),
                    (
                      DhikrScope.daily,
                      'خلال اليوم',
                      Icons.event_available_outlined,
                    ),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      avatar: Icon(option.$3, size: 16),
                      selected: _scope == option.$1,
                      onSelected: (_) => setState(() => _scope = option.$1),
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
                      final key = _key(entry);
                      final count = entry.count;
                      final current = _tapped[key] ?? 0;
                      final done = count != null && current >= count;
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
                              const SizedBox(height: 8),
                              SelectableText(
                                entry.arabic,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  color: c.ink,
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 26,
                                  height: 1.75,
                                ),
                              ),
                              if (entry.note case final note?) ...[
                                const SizedBox(height: 8),
                                Text(
                                  note,
                                  style: TextStyle(
                                    color: c.secondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              if (count != null) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: [
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: quranEmerald,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: done
                                            ? null
                                            : () => setState(
                                                () =>
                                                    _tapped[key] = current + 1,
                                              ),
                                        icon: Icon(
                                          done
                                              ? Icons.check_rounded
                                              : Icons.add_rounded,
                                        ),
                                        label: Text(
                                          done
                                              ? 'اكتمل التكرار'
                                              : '${_ar(current)} من ${_ar(count)}',
                                        ),
                                      ),
                                      if (current > 0)
                                        IconButton(
                                          tooltip: 'تراجع عن عدّة',
                                          onPressed: () => setState(
                                            () => _tapped[key] = current - 1,
                                          ),
                                          icon: const Icon(Icons.undo_rounded),
                                        ),
                                    ],
                                  ),
                                ),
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
}
