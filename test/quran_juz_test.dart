import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/quran_juz.dart';
import 'package:instinct_relay/services/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Tanzil boundaries cover all 30 parts with correct named starts',
    () async {
      final surahs = await loadQuranText();
      final juz = await loadQuranJuz(surahs);
      expect(juz, hasLength(30));
      expect((juz.first.surah, juz.first.ayah, juz.first.page), (1, 1, 1));
      expect((juz[1].surah, juz[1].ayah, juz[1].page), (2, 142, 22));
      expect(
        (juz[28].commonName, juz[28].surah, juz[28].ayah, juz[28].page),
        ('تبارك', 67, 1, 562),
      );
      expect(
        (juz[29].commonName, juz[29].surah, juz[29].ayah, juz[29].page),
        ('عمّ', 78, 1, 582),
      );
      for (var i = 1; i < juz.length; i++) {
        expect(juz[i].page, greaterThan(juz[i - 1].page));
      }
    },
  );
}
