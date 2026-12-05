/// Offline content banks. Used as the announced fallback when the model
/// cannot produce valid content - never silently.

/// Hangman words: common Arabic nouns, 3-7 letters, no diacritics.
const kHangmanWords = [
  'شجرة', 'قمر', 'نجمة', 'بحر', 'جبل', 'كتاب', 'قلم', 'مدرسة',
  'صديق', 'عائلة', 'برتقال', 'فراشة', 'قهوة', 'مفتاح', 'نافذة', 'حديقة',
  'طائر', 'سماء', 'وردة', 'قطار', 'مطر', 'شمس', 'جسر', 'ساعة',
];

class TriviaItem {
  const TriviaItem(this.question, this.options, this.answer);
  final String question;
  final List<String> options; // exactly 4
  final int answer; // 0-based
}

const kTriviaBank = [
  TriviaItem('ما هي أكبر دولة عربية من حيث المساحة؟', ['الجزائر', 'مصر', 'السعودية', 'ليبيا'], 0),
  TriviaItem('كم عدد سور القرآن الكريم؟', ['110', '114', '116', '120'], 1),
  TriviaItem('ما هي عاصمة فلسطين؟', ['رام الله', 'نابلس', 'القدس', 'غزة'], 2),
  TriviaItem('أي كوكب يُلقّب بالكوكب الأحمر؟', ['الزهرة', 'المريخ', 'المشتري', 'عطارد'], 1),
  TriviaItem('كم عدد أركان الإسلام؟', ['أربعة', 'خمسة', 'ستة', 'سبعة'], 1),
  TriviaItem('ما هي أطول سلسلة جبال في العالم؟', ['الهيمالايا', 'الألب', 'الأنديز', 'الأطلس'], 2),
  TriviaItem('من مخترع المصباح الكهربائي؟', ['نيوتن', 'أينشتاين', 'إديسون', 'تسلا'], 2),
  TriviaItem('كم عدد لاعبي كرة القدم في الفريق داخل الملعب؟', ['9', '10', '11', '12'], 2),
  TriviaItem('ما هو أكبر محيطات الأرض؟', ['الأطلسي', 'الهندي', 'المتجمد', 'الهادئ'], 3),
  TriviaItem('في أي قارة تقع مصر؟', ['آسيا', 'أفريقيا', 'أوروبا', 'أمريكا'], 1),
];

class RiddleItem {
  const RiddleItem(this.riddle, this.answer);
  final String riddle;
  final String answer;
}

const kRiddleBank = [
  RiddleItem('له أسنان ولا يعض، فما هو؟', 'مشط'),
  RiddleItem('يكتب ولا يقرأ، فما هو؟', 'قلم'),
  RiddleItem('يمشي بلا أرجل ويدخل الأذن، فما هو؟', 'صوت'),
  RiddleItem('كلي ثقوب ومع ذلك أحفظ الماء، فمن أنا؟', 'إسفنج'),
  RiddleItem('ما الشيء الذي كلما أخذت منه كبر؟', 'حفرة'),
  RiddleItem('له عين واحدة ولا يرى، فما هو؟', 'إبرة'),
  RiddleItem('يحملك وتحمله، فما هو؟', 'حذاء'),
  RiddleItem('ما الشيء الذي يزيد كلما نقص؟', 'عمر'),
  RiddleItem('أخضر في الأرض، أسود في السوق، أحمر في البيت، فما هو؟', 'شاي'),
  RiddleItem('يسمعك بلا أذن ويرد كلامك بلا لسان، فما هو؟', 'صدى'),
];

/// Word-chain starters and fallback replies, grouped by first letter
/// (normalized). Only letters with entries are used for fallbacks.
const kChainWords = [
  'أسد', 'أرنب', 'بطة', 'باب', 'تفاح', 'تمساح', 'ثعلب', 'ثلج',
  'جمل', 'جزر', 'حوت', 'حمار', 'خروف', 'خيار', 'دب', 'دجاج',
  'ذرة', 'رمان', 'ريش', 'زرافة', 'زيتون', 'سيف', 'سمك', 'شمس',
  'شجرة', 'صقر', 'صبار', 'ضفدع', 'طاووس', 'طماطم', 'ظبي', 'عنب',
  'عصفور', 'غراب', 'غزال', 'فيل', 'فجل', 'قرد', 'قمر', 'قط',
  'كلب', 'كرسي', 'ليمون', 'ليل', 'موز', 'مطر', 'نمر', 'نجم',
  'هدهد', 'هر', 'ورد', 'وسادة', 'يد', 'يقطين',
];
