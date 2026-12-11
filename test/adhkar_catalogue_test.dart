import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/adhkar_catalogue.dart';
import 'package:instinct_relay/services/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'offline catalogue keeps variants, verified Quran verses and repeats',
    () async {
      final entries = await loadAdhkar();
      expect(entries, hasLength(218));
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
      final prayer = adhkarFor(entries, DhikrScope.prayer).toList();
      expect(prayer.map((e) => e.number), [66, 67, 68, 69, 70, 71, 72, 73]);
      expect(prayer[0].parts.map((p) => p.count), [3, null]);
      expect(prayer[1].count, isNull);
      expect(prayer[3].parts.map((p) => p.count), [33, 33, 33, null]);
      expect(prayer[6].note, contains('الفجر والمغرب'));
      final sleep = adhkarFor(entries, DhikrScope.sleep).toList();
      expect(sleep.firstWhere((e) => e.number == 104).count, isNull);
      expect(
        sleep.firstWhere((e) => e.number == 104).note,
        contains('إحدى الروايات'),
      );
      expect(
        sleep.firstWhere((e) => e.number == 106).parts.map((p) => p.count),
        [33, 33, 34],
      );
      expect(adhkarFor(entries, DhikrScope.waking), hasLength(4));
      final food = adhkarFor(entries, DhikrScope.food).toList();
      expect(food.map((e) => e.number), [
        178,
        178,
        179,
        179,
        180,
        181,
        182,
        183,
        187,
      ]);
      final weather = adhkarFor(entries, DhikrScope.weather).toList();
      expect(weather.map((e) => e.number), List.generate(9, (i) => 166 + i));
      expect(weather.every((e) => e.count == null), isTrue);
      expect(
        weather.firstWhere((e) => e.number == 168).note,
        contains('عبد الله بن الزبير'),
      );
      expect(
        weather.firstWhere((e) => e.number == 170).arabic.split('أَغِثْنَا'),
        hasLength(4),
      );
      final fasting = adhkarFor(entries, DhikrScope.fasting).toList();
      expect(fasting.map((e) => e.number), [175, 176, 177, 184, 185, 186]);
      expect(
        fasting.firstWhere((e) => e.number == 177).note,
        contains('عبد الله بن عمرو'),
      );
      expect(fasting.firstWhere((e) => e.number == 185).parts, isEmpty);
      expect(fasting.last.arabic.split('صَائِمٌ'), hasLength(3));
      expect(adhkarFor(entries, DhikrScope.travel).map((e) => e.variant), [
        'عند السفر',
        'عند الرجوع من السفر',
      ]);
      final istikharah = adhkarFor(entries, DhikrScope.istikharah).toList();
      expect(istikharah.map((e) => e.number), [74, 74]);
      expect(istikharah.map((e) => e.variant).toSet(), hasLength(2));
      for (final e in istikharah) {
        expect(e.arabic, contains('[يُسمّي حاجته]'));
        expect(e.arabic, isNot(contains('{{need}}')));
        expect(e.optional, isTrue);
        expect(e.count, isNull);
      }
      expect(sleep.where((e) => e.number >= 112).map((e) => e.number), [
        112,
        113,
        114,
        115,
      ]);
      expect(sleep.firstWhere((e) => e.number == 114).note, contains('ثلاثًا'));
      expect(
        sleep
            .where((e) => e.number == 114 || e.number == 115)
            .every((e) => e.parts.isEmpty),
        isTrue,
      );
      final witr = adhkarFor(entries, DhikrScope.witr).toList();
      expect(witr.map((e) => e.number), [116, 117, 118, 119]);
      expect(witr.take(3).every((e) => e.optional), isTrue);
      expect(witr[2].note, contains('أثر عمر'));
      expect(witr.last.parts.map((p) => p.count), [3, null]);
      expect(witr.last.note, contains('رواية الدارقطني'));
      final extra = {
        DhikrScope.clothing: [5, 6, 7, 8, 9],
        DhikrScope.purification: [10, 11, 12, 13, 14, 15],
        DhikrScope.mosque: [19, 20, 21],
        DhikrScope.adhan: [22, 23, 24, 25, 26],
      };
      for (final option in extra.entries) {
        final rows = adhkarFor(entries, option.key).toList();
        expect(rows.map((row) => row.number), option.value);
        expect(
          rows.every((row) => row.variant != null && row.count == null),
          isTrue,
        );
      }
      final adhan = adhkarFor(entries, DhikrScope.adhan).toList();
      expect(adhan[0].note, contains('المؤذّن'));
      expect(adhan[2].parts, isEmpty);
      expect(adhan[2].note, contains('يصلّي على النبي'));
      expect(adhan[3].arabic, contains('[إِنَّكَ'));
      expect(adhan.last.parts, isEmpty);
      expect(adhan.last.note, contains('لم تُعيّن'));
      final surahs = await loadQuranText();
      final social = entries
          .where((e) => e.number >= 188 && e.number <= 205)
          .toList();
      expect(social.map((e) => e.number), List.generate(18, (i) => 188 + i));
      DhikrEntry atSocial(int n) => social.firstWhere((e) => e.number == n);
      expect(atSocial(188).parts.map((p) => p.label), [
        'العاطس',
        'مَن سمعه',
        'ردّ العاطس',
      ]);
      expect(social.where((e) => e.count != null).map((e) => e.number), [195]);
      expect(atSocial(195).count, 100);
      expect(atSocial(194).note, contains('سرًّا'));
      expect(atSocial(199).parts, isEmpty);
      expect(
        atSocial(199).note,
        contains('أول سورة الكهف، وفي رواية من آخرها'),
      );
      expect(atSocial(202).note, contains('بعد ردّ القرض'));

      final care = entries
          .where((e) => e.number >= 145 && e.number <= 165)
          .toList();
      expect(
        care.map((e) => e.number).toSet(),
        List.generate(21, (i) => 145 + i).toSet(),
      );
      DhikrEntry caring(int n) => care.firstWhere((e) => e.number == n);
      expect(caring(145).parts.map((p) => p.label), [
        'المهنّئ',
        'ردّ المهنَّأ',
      ]);
      expect(care.where((e) => e.count != null).map((e) => e.number), [148]);
      expect(caring(148).count, 7);
      expect(caring(149).parts, isEmpty);
      final ayah = surahs[1].verses[155];
      expect(
        caring(154).parts.first.arabic,
        '﴿${ayah.substring(ayah.indexOf('إِنَّا لِلَّهِ'))}﴾',
      );
      expect(caring(155).arabic, contains('لِفُلَانٍ'));
      expect(caring(155).arabic, isNot(contains('{{')));
      for (final number in [160, 162]) {
        expect(
          care.where((e) => e.number == number).map((e) => e.variant).toSet(),
          hasLength(2),
        );
      }
      expect(
        care.lastWhere((e) => e.number == 162).note,
        contains('ليست لفظ حديث'),
      );
      expect(caring(164).note, contains('لا لفظٌ لازم'));

      final hardship = entries
          .where((e) => e.number >= 120 && e.number <= 144)
          .toList();
      expect(hardship.map((e) => e.number), List.generate(25, (i) => 120 + i));
      DhikrEntry difficulty(int n) => hardship.firstWhere((e) => e.number == n);
      expect(hardship.where((e) => e.count != null).map((e) => e.number), [
        130,
      ]);
      expect(difficulty(130).count, 3);
      expect(difficulty(130).note, contains('أثر ابن عباس'));
      expect(difficulty(138).parts, isEmpty);
      expect(difficulty(138).note, contains('العدد للنفث'));
      expect(difficulty(136).arabic, contains('بِفَضْلِكَ'));
      for (final (number, surah, ayah, from) in [
        (124, 21, 87, 'لَّآ إِلَٰهَ'),
        (128, 3, 173, 'حَسْبُنَا'),
      ]) {
        final ayahText = surahs[surah - 1].verses[ayah - 1];
        expect(
          difficulty(number).arabic,
          '﴿${ayahText.substring(ayahText.indexOf(from))}﴾',
        );
      }
      expect(difficulty(135).arabic, surahs[56].verses[2]);

      final inside = adhkarFor(entries, DhikrScope.inPrayer).toList();
      expect(inside.map((e) => e.number), List.generate(39, (i) => 27 + i));
      DhikrEntry at(int n) => inside.firstWhere((e) => e.number == n);
      expect(inside.where((e) => !e.optional).map((e) => e.number), [
        38,
        39,
        52,
      ]);
      expect(at(31).parts.map((p) => p.count), [3, 3, 3, null]);
      expect(at(32).note, contains('التهجّد'));
      expect(at(35).arabic, at(43).arabic);
      expect(at(38).note, contains('حال الرفع'));
      expect(at(40).note, contains('ليست خطوة لازمة'));
      expect(at(41).count, 3);
      final verse = surahs[22].verses[13];
      expect(
        at(50).arabic,
        endsWith('﴿${verse.substring(verse.indexOf('فَتَبَارَكَ'))}﴾'),
      );
      expect(at(59).note, contains('دُبُر كل صلاة'));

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
