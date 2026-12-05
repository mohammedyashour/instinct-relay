import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/arabic_text.dart';
import 'package:instinct_relay/services/games/game_formats.dart';

void main() {
  test('parseTag: tagged and loose forms', () {
    expect(parseTag('<<word قمر>>', 'word'), 'قمر');
    expect(parseTag('word: نجمة', 'word'), 'نجمة');
    expect(parseTag('nothing here', 'word'), isNull);
  });

  test('parseArabicWord picks the first clean Arabic token', () {
    expect(parseArabicWord('<<word شجرة>>'), 'شجرة');
    expect(parseArabicWord('شجرة'), 'شجرة');
    expect(parseArabicWord('<<word شجرة كبيرة>>'), 'شجرة');
    expect(parseArabicWord('123'), isNull);
    expect(parseArabicWord('hello world'), isNull);
  });

  test('parseTrivia: valid, bad option count, bad answer', () {
    final t = parseTrivia(
      '<<question ما عاصمة فلسطين؟>>\n<<options غزة|القدس|نابلس|حيفا>>\n<<answer 2>>',
    );
    expect(t, isNotNull);
    expect(t!.answer, 1);
    expect(t.options.length, 4);
    expect(
      parseTrivia('<<question س؟>>\n<<options أ|ب>>\n<<answer 1>>'),
      isNull,
    );
    expect(
      parseTrivia(
        '<<question سؤال طويل كافي؟>>\n<<options أ|ب|ج|د>>\n<<answer 7>>',
      ),
      isNull,
    );
    expect(parseTrivia('<<question سؤال طويل كافي؟>>\n<<answer 1>>'), isNull);
  });

  test('parseRiddle', () {
    final r = parseRiddle('<<riddle له أسنان ولا يعض؟>>\n<<answer مشط>>');
    expect(r, isNotNull);
    expect(r!.answer, 'مشط');
    expect(parseRiddle('<<riddle قصير>>'), isNull);
  });

  test('parseJudge', () {
    expect(parseJudge('<<judge نعم>>'), isTrue);
    expect(parseJudge('<<judge لا>>'), isFalse);
    expect(parseJudge('<<judge yes>>'), isTrue);
    expect(parseJudge('<<judge no>>'), isFalse);
    expect(parseJudge('صح'), isTrue);
    expect(parseJudge('مش متأكد'), isNull);
  });

  test('parseGuess and parseRpsPick', () {
    expect(parseGuess('<<guess قطة>>'), 'قطة');
    expect(parseGuess('هل هو حيوان؟'), isNull);
    expect(parseRpsPick('<<pick حجرة>>'), 'حجرة');
    expect(parseRpsPick('<<pick ورقة>>'), 'ورقة');
    expect(parseRpsPick('مقص!'), 'مقص');
    expect(parseRpsPick('لا أدري'), isNull);
  });

  test('fallbacks are deterministic and respect used words', () {
    expect(hangmanFallback(0), hangmanFallback(0));
    expect(triviaFallback(1).options.length, 4);
    expect(riddleFallback(2).answer.isNotEmpty, isTrue);
    final w = chainFallback('س', {});
    expect(w, isNotNull);
    expect(firstLetterOf(w!), 'س');
    final used = {normalizeArabic('سيف'), normalizeArabic('سمك')};
    final w2 = chainFallback('س', used);
    expect(w2 == null || !used.contains(normalizeArabic(w2)), isTrue);
    expect(chainFallback('ظ', {}), isNotNull);
    expect(chainFallback('ؤ', {}), isNull);
  });
}
