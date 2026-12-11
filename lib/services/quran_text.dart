import 'dart:convert';

import 'package:flutter/services.dart';

class QuranSurah {
  const QuranSurah(this.number, this.name, this.englishName, this.verses);

  final int number;
  final String name;
  final String englishName;
  final List<String> verses;

  /// Tanzil stores the unnumbered opening on the same line as verse one.
  /// Separate only the display; the asset and [verses] stay unchanged.
  ({String opening, String firstVerse}) get openingDisplay {
    final first = verses.first;
    if (number == 1 || number == 9) return (opening: '', firstVerse: first);
    final prefix = RegExp(r'^بّ?ِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ')
        .firstMatch(first);
    if (prefix == null) throw const FormatException('Missing opening Basmala');
    return (
      opening: first.substring(0, prefix.end - 1),
      firstVerse: first.substring(prefix.end),
    );
  }
}

Future<List<QuranSurah>> loadQuranText() async {
  final data = await Future.wait([
    rootBundle.loadString('assets/quran/tanzil-uthmani.txt'),
    rootBundle.loadString('assets/quran/surah-names.json'),
  ]);
  return parseQuranText(data[0], data[1]);
}

List<QuranSurah> parseQuranText(String text, String namesJson) {
  final names = (jsonDecode(namesJson) as List).cast<Map<String, dynamic>>();
  final verses = List.generate(114, (_) => <String>[]);
  var count = 0;
  var previousSurah = 0;
  for (final line in const LineSplitter().convert(text)) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final columns = line.split('|');
    if (columns.length != 3 || columns[2].isEmpty) {
      throw const FormatException('Invalid Quran text row');
    }
    final number = int.parse(columns[0]);
    final verse = int.parse(columns[1]);
    if (number < 1 ||
        number > 114 ||
        number < previousSurah ||
        number > previousSurah + 1 ||
        verse != verses[number - 1].length + 1) {
      throw const FormatException('Invalid Quran verse order');
    }
    // Deliberately do not trim, normalize or modify the verse text.
    verses[number - 1].add(columns[2]);
    previousSurah = number;
    count++;
  }
  if (names.length != 114 || previousSurah != 114 || count != 6236) {
    throw const FormatException('Incomplete Quran text');
  }
  return List.unmodifiable(
    List.generate(
      114,
      (i) => QuranSurah(
        i + 1,
        names[i]['name'] as String,
        names[i]['en'] as String,
        List<String>.unmodifiable(verses[i]),
      ),
    ),
  );
}

final _marks = RegExp(r'[\u0610-\u061a\u0640\u064b-\u065f\u0670\u06d6-\u06ed]');
final _alefs = RegExp('[أإآٱ]');

String normalizeQuranSearch(String text) => text
    .toLowerCase()
    .replaceAll(_marks, '')
    .replaceAll(_alefs, 'ا')
    .replaceAll(RegExp('[يىی]'), 'ي')
    .replaceAll(RegExp('[کك]'), 'ك')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[٠-٩۰-۹]'), '');

Iterable<QuranSurah> findSurahs(List<QuranSurah> surahs, String query) {
  final q = normalizeQuranSearch(query.trim());
  final number = int.tryParse(
    query.trim().split('').map((char) {
      final code = char.codeUnitAt(0);
      if (code >= 0x660 && code <= 0x669) return '${code - 0x660}';
      if (code >= 0x6f0 && code <= 0x6f9) return '${code - 0x6f0}';
      return char;
    }).join(),
  );
  if (number != null) return surahs.where((s) => s.number == number);
  if (q.isEmpty) return surahs;
  final name = q.startsWith('سوره ') ? q.substring(5).trimLeft() : q;
  return surahs.where(
    (s) =>
        normalizeQuranSearch(s.name).contains(name) ||
        s.englishName.toLowerCase().contains(name),
  );
}
