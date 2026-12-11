import 'dart:convert';

import 'package:flutter/services.dart';

import 'quran_text.dart';

enum DhikrScope {
  both,
  morning,
  evening,
  daily,
  prayer,
  sleep,
  waking,
  home,
  food,
  travel,
  clothing,
  purification,
  mosque,
  adhan,
  inPrayer,
  istikharah,
  witr,
  distress,
  protection,
  faith,
  family,
  illness,
  bereavement,
  funeral,
  weather,
  fasting,
  social,
  praise,
  pilgrimage,
  remembrance,
}

class DhikrPart {
  const DhikrPart(this.arabic, this.count, [this.label]);
  final String? label;
  final String arabic;
  final int? count;
}

class DhikrEntry {
  const DhikrEntry(
    this.number,
    this.scope,
    this.parts,
    this.note,
    this.variant,
    this.optional,
  );
  final int number;
  final DhikrScope scope;
  final List<DhikrPart> parts;
  final String? note, variant;
  final bool optional;
  String get arabic => parts.map((p) => p.arabic).join('\n\n');
  int? get count => parts.length == 1 ? parts.single.count : null;
}

Future<List<DhikrEntry>> loadAdhkar() async {
  final raw = await rootBundle.loadString('assets/adhkar/catalogue.json');
  return parseAdhkar(raw, await loadQuranText());
}

String _quranPart(List<QuranSurah> surahs, Object raw) {
  return (raw as List)
      .map((range) {
        final r = (range as List).cast<int>();
        final surah = surahs[r[0] - 1];
        final from = r[1];
        final to = r[2];
        final arabic = <String>[
          if (from == 1 && surah.openingDisplay.opening.isNotEmpty)
            surah.openingDisplay.opening,
          [
            for (var n = from; n <= to; n++)
              if (n == 1)
                surah.openingDisplay.firstVerse
              else
                surah.verses[n - 1],
          ].join('\u00a0۝ '),
        ];
        return arabic.join('\n');
      })
      .join('\n\n');
}

List<DhikrEntry> parseAdhkar(String raw, List<QuranSurah> surahs) {
  final data = jsonDecode(raw) as Map<String, dynamic>;
  if (data['version'] != '0.0.5')
    throw const FormatException('Unknown adhkar release');
  final rows = (data['entries'] as List).cast<Map<String, dynamic>>();
  final seen = <String>{};
  final numbers = <int>{};
  final result = <DhikrEntry>[];
  var last = 0;
  for (final row in rows) {
    final n = row['number'] as int;
    final scope = DhikrScope.values.byName(row['scope'] as String);
    final variant = row['variant'] as String?;
    if (n < 1 ||
        n > 267 ||
        n < last ||
        !seen.add('$n:${scope.name}:$variant')) {
      throw const FormatException('Invalid adhkar order');
    }
    numbers.add(last = n);
    final parts = <DhikrPart>[];
    for (final part in (row['parts'] as List).cast<Map<String, dynamic>>()) {
      final count = part['count'] as int?;
      final verses = part['quran'];
      var arabic = verses == null
          ? part['arabic'] as String
          : _quranPart(surahs, verses);
      if (part['quranTail'] case final List<dynamic> tail) {
        final verse = surahs[(tail[0] as int) - 1].verses[(tail[1] as int) - 1];
        final start = verse.indexOf(tail[2] as String);
        if (start < 0) throw const FormatException('Missing Qur’an ending');
        final bound = tail.length == 4 ? tail[3] : null;
        final end = bound is String ? verse.indexOf(bound, start) : -1;
        if (bound is String && end < 0)
          throw const FormatException('Missing Qur’an excerpt end');
        final first = verse.substring(
          start,
          bound is String ? end + bound.length : null,
        );
        final later = bound is int
            ? surahs[(tail[0] as int) - 1].verses.sublist(tail[1] as int, bound)
            : const <String>[];
        final excerpt = '﴿${[first, ...later].join('\u00a0۝ ')}﴾';
        arabic = arabic.isEmpty ? excerpt : '$arabic $excerpt';
      }
      if (n == 75)
        arabic = 'أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ\n\n$arabic';
      if (arabic.trim().isEmpty ||
          (count != null && (count < 1 || count > 100))) {
        throw const FormatException('Invalid adhkar text/repeat');
      }
      parts.add(DhikrPart(arabic, count, part['label'] as String?));
    }
    final guidanceOnly = {
      24: DhikrScope.adhan,
      26: DhikrScope.adhan,
      114: DhikrScope.sleep,
      115: DhikrScope.sleep,
      133: DhikrScope.faith,
      138: DhikrScope.faith,
      140: DhikrScope.faith,
      141: DhikrScope.faith,
      142: DhikrScope.faith,
      143: DhikrScope.faith,
      149: DhikrScope.illness,
      185: DhikrScope.fasting,
      199: DhikrScope.faith,
      for (final n in [219, 220, 221, 222, 223]) n: DhikrScope.praise,
      for (final n in [224, 225, 226]) n: DhikrScope.social,
      228: DhikrScope.daily,
      229: DhikrScope.daily,
      238: DhikrScope.pilgrimage,
      242: DhikrScope.daily,
      244: DhikrScope.protection,
      for (final n in [248, 249, 251, 252, 253, 266]) n: DhikrScope.remembrance,
      267: DhikrScope.sleep,
    };
    if (parts.isEmpty &&
        (guidanceOnly[n] != scope ||
            (row['note'] as String?)?.trim().isNotEmpty != true)) {
      throw const FormatException('Missing adhkar parts');
    }
    result.add(
      DhikrEntry(
        n,
        scope,
        List.unmodifiable(parts),
        row['note'] as String?,
        variant,
        row['optional'] == true,
      ),
    );
  }
  if (numbers.length != 267 || result.length != 280)
    throw const FormatException('Incomplete adhkar');
  return List.unmodifiable(result);
}

Iterable<DhikrEntry> adhkarFor(List<DhikrEntry> entries, DhikrScope scope) =>
    entries.where(
      (entry) =>
          entry.scope == scope ||
          ((scope == DhikrScope.morning || scope == DhikrScope.evening) &&
              entry.scope == DhikrScope.both),
    );
