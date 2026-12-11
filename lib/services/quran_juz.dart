import 'dart:convert';

import 'package:flutter/services.dart';

import 'quran_text.dart';

class QuranJuz {
  const QuranJuz(this.number, this.surah, this.ayah, this.page);
  final int number, surah, ayah, page;
  String? get commonName => switch (number) {
    29 => 'تبارك',
    30 => 'عمّ',
    _ => null,
  };
}

Future<List<QuranJuz>> loadQuranJuz(List<QuranSurah> surahs) async =>
    parseQuranJuz(
      await rootBundle.loadString('assets/quran/juz-tanzil-v1.json'),
      surahs,
    );

List<QuranJuz> parseQuranJuz(String data, List<QuranSurah> surahs) {
  final rows = jsonDecode(data) as List;
  if (rows.length != 30)
    throw const FormatException('Expected 30 juz boundaries');
  final result = <QuranJuz>[];
  for (final row in rows) {
    if (row is! List || row.length != 3 || row.any((item) => item is! int)) {
      throw const FormatException('Invalid juz boundary');
    }
    final r = row.cast<int>();
    final s = r[0], a = r[1], p = r[2];
    if (s < 1 ||
        s > surahs.length ||
        a < 1 ||
        a > surahs[s - 1].verses.length ||
        p < 1 ||
        p > 604 ||
        (result.isNotEmpty &&
            (p <= result.last.page ||
                s < result.last.surah ||
                (s == result.last.surah && a <= result.last.ayah)))) {
      throw const FormatException('Invalid juz boundary');
    }
    result.add(QuranJuz(result.length + 1, s, a, p));
  }
  return List.unmodifiable(result);
}
