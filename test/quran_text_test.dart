import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'packaged text has all surahs and numbered verses without network',
    () async {
      final surahs = await loadQuranText();
      expect(surahs.length, 114);
      expect(surahs.fold<int>(0, (sum, s) => sum + s.verses.length), 6236);
      expect(surahs.first.verses.length, 7);
      expect(surahs[1].verses.length, 286);
      const basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
      expect(surahs.first.verses.first, basmala);
      expect(surahs[111].verses.first, startsWith('$basmala '));
      expect(surahs[8].verses.first, isNot(startsWith(basmala)));
      expect(surahs.last.verses.length, 6);
      for (final s in surahs) {
        final display = s.openingDisplay;
        if (s.number == 1 || s.number == 9) {
          expect(display.opening, isEmpty);
          expect(display.firstVerse, s.verses.first);
        } else {
          expect(display.opening, isNotEmpty);
          expect('${display.opening} ${display.firstVerse}', s.verses.first);
          expect(
            display.opening.startsWith('بّ'),
            s.number == 95 || s.number == 97,
          );
        }
      }
    },
  );

  test('indexes by Arabic name, English name and number', () async {
    final surahs = await loadQuranText();
    for (final query in ['سورة الإخلاص', 'Al-Ikhlaas', '١١٢', '۱۱۲', '112']) {
      expect(findSurahs(surahs, query).single.number, 112);
    }
    expect(findSurahs(surahs, '999'), isEmpty);
  });
}
