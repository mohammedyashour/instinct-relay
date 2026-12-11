import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/adhkar_catalogue.dart';
import 'package:instinct_relay/services/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'offline catalogue keeps variants, verified Quran verses and repeats',
    () async {
      final entries = await loadAdhkar();
      expect(entries, hasLength(30));
      final morning = adhkarFor(entries, DhikrScope.morning).toList();
      final evening = adhkarFor(entries, DhikrScope.evening).toList();
      expect(morning.map((e) => e.number), isNot(contains(96)));
      expect(evening.map((e) => e.number), isNot(contains(93)));
      expect(morning.map((e) => e.number), isNot(contains(97)));
      for (final no in [94, 95, 96]) {
        expect(evening.map((e) => e.number), isNot(contains(no)));
      }
      expect(adhkarFor(entries, DhikrScope.daily).single.count, 100);
      expect(
        morning.firstWhere((e) => e.number == 77).arabic,
        startsWith('أَصْبَحْنَا'),
      );
      expect(
        evening.firstWhere((e) => e.number == 77).arabic,
        startsWith('أَمْسَيْنَا'),
      );
      expect(evening.firstWhere((e) => e.number == 97).count, 3);
      expect(
        morning.firstWhere((e) => e.number == 92).note,
        contains('مرة واحدة'),
      );
      final surahs = await loadQuranText();
      expect(morning.first.arabic, endsWith(surahs[1].verses[254]));
      final lastThree = morning.firstWhere((e) => e.number == 76);
      expect(lastThree.count, 3);
      for (final surah in surahs.skip(111)) {
        expect(lastThree.arabic, contains(surah.openingDisplay.firstVerse));
        expect(lastThree.arabic, contains(surah.verses.last));
      }
    },
  );
}
