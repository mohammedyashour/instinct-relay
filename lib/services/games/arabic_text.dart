/// Arabic text helpers for the word games: normalization so answers match
/// regardless of alef/ya/ta-marbuta forms, and last-letter rules.

final _diacritics = RegExp(r'[ً-ْٰـ]');

/// Normalize for comparison: strip diacritics/tatweel, unify alef forms,
/// ya/alef-maqsura, ta-marbuta, hamza-on-waw/ya.
String normalizeArabic(String s) {
  var t = s.trim().replaceAll(_diacritics, '');
  t = t
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ئ', 'ي')
      .replaceAll('ؤ', 'و');
  return t;
}

/// True when [s] is one Arabic word of 2-12 letters (no spaces/digits).
bool isArabicWord(String s) {
  final t = s.trim();
  if (t.length < 2 || t.length > 12) return false;
  return RegExp(r'^[\u0621-\u064A]+$').hasMatch(t);
}

/// The normalized last letter of [word] (ta-marbuta counts as ه).
String lastLetterOf(String word) {
  final t = normalizeArabic(word);
  return t.isEmpty ? '' : t[t.length - 1];
}

/// Normalized first letter of [word].
String firstLetterOf(String word) {
  final t = normalizeArabic(word);
  return t.isEmpty ? '' : t[0];
}

/// Loose answer match: equal after normalization, or one contains the other
/// (for answers like "القمر" vs "قمر").
bool arabicAnswerMatches(String user, String answer) {
  final u = normalizeArabic(user);
  final a = normalizeArabic(answer);
  if (u.isEmpty || a.isEmpty) return false;
  return u == a ||
      (a.length >= 2 && u.contains(a)) ||
      (u.length >= 2 && a.contains(u));
}
