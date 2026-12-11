import 'dart:convert';

import 'package:flutter/services.dart';

import 'quran_text.dart';

enum DhikrScope { both, morning, evening, daily }

class DhikrEntry {
  const DhikrEntry(this.number, this.scope, this.arabic, this.count);
  final int number;
  final DhikrScope scope;
  final String arabic;
  final int? count;
  String get reference => 'حصن المسلم • $number';
  String? get note => switch (number) {
    76 => 'تُقرأ كلّ سورة ثلاث مرات.',
    92 => 'عشر مرات، أو مرة واحدة عند الكسل، كما ورد في حصن المسلم.',
    96 => 'مائة مرة في اليوم، وليس لكلٍّ من الصباح والمساء على حدة.',
    _ => null,
  };
}

Future<List<DhikrEntry>> loadAdhkar() async {
  final raw = await rootBundle.loadString('assets/adhkar/morning-evening.json');
  return parseAdhkar(raw, await loadQuranText());
}

List<DhikrEntry> parseAdhkar(String raw, List<QuranSurah> surahs) {
  final data = jsonDecode(raw) as Map<String, dynamic>;
  if (data['version'] != '0.0.5')
    throw const FormatException('Unknown adhkar release');
  final rows = (data['entries'] as List).cast<Map<String, dynamic>>();
  final seen = <String>{};
  final numbers = <int>{};
  final result = <DhikrEntry>[];
  for (final row in rows) {
    final n = row['number'] as int;
    final scope = DhikrScope.values.byName(row['scope'] as String);
    final count = row['count'] as int?;
    if (n < 75 ||
        n > 98 ||
        !seen.add('$n:${scope.name}') ||
        (count != null && (count < 1 || count > 100))) {
      throw const FormatException('Invalid adhkar row');
    }
    numbers.add(n);
    final arabic = switch (n) {
      75 =>
        'أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ\n\n${surahs[1].verses[254]}',
      76 => [
        for (final surah in surahs.skip(111))
          '${surah.openingDisplay.opening}\n${surah.openingDisplay.firstVerse} ۝ ${surah.verses.skip(1).join(' ۝ ')}',
      ].join('\n\n'),
      _ => row['arabic'] as String,
    };
    if (arabic.trim().isEmpty) throw const FormatException('Empty dhikr');
    result.add(DhikrEntry(n, scope, arabic, count));
  }
  if (numbers.length != 24 || result.length != 30)
    throw const FormatException('Incomplete adhkar');
  return List.unmodifiable(result);
}

Iterable<DhikrEntry> adhkarFor(List<DhikrEntry> entries, DhikrScope scope) =>
    entries.where(
      (entry) =>
          entry.scope == scope ||
          (scope != DhikrScope.daily && entry.scope == DhikrScope.both),
    );
