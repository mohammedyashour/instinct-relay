import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/arabic_text.dart';

void main() {
  test('normalizeArabic unifies forms and strips diacritics', () {
    expect(normalizeArabic('أحمد'), 'احمد');
    expect(normalizeArabic('إبراهيم'), 'ابراهيم');
    expect(normalizeArabic('مدرسة'), 'مدرسه');
    expect(normalizeArabic('على'), 'علي');
    expect(normalizeArabic('شَجَرَة'), 'شجره');
    expect(normalizeArabic('  قمر  '), 'قمر');
  });

  test('isArabicWord', () {
    expect(isArabicWord('شجرة'), isTrue);
    expect(isArabicWord('شجرة كبيرة'), isFalse);
    expect(isArabicWord('tree'), isFalse);
    expect(isArabicWord('ش1'), isFalse);
    expect(isArabicWord('ش'), isFalse);
  });

  test('first/last letter rules (ta-marbuta counts as ه)', () {
    expect(lastLetterOf('شجرة'), 'ه');
    expect(lastLetterOf('قلم'), 'م');
    expect(lastLetterOf('موسى'), 'ي');
    expect(firstLetterOf('أرنب'), 'ا');
  });

  test('arabicAnswerMatches tolerates forms and ال', () {
    expect(arabicAnswerMatches('قمر', 'القمر'), isTrue);
    expect(arabicAnswerMatches('مشط', 'المشط'), isTrue);
    expect(arabicAnswerMatches('احمد', 'أحمد'), isTrue);
    expect(arabicAnswerMatches('شاي', 'الشاي'), isTrue);
    expect(arabicAnswerMatches('برتقال', 'تفاح'), isFalse);
    expect(arabicAnswerMatches('', 'قمر'), isFalse);
  });
}
