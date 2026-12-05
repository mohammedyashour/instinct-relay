import 'arabic_text.dart';
import 'word_banks.dart';

/// Tolerant parsers for the word/quiz game formats. Same contract as
/// move_parse: the model gets one retry, then the caller falls back to the
/// local banks - announced, never silent.

/// Extracts <<tag value>> from [raw], tolerating missing brackets/spaces.
String? parseTag(String raw, String tag) {
  final m = RegExp(
    '<<\\s*$tag\\s+([\\s\\S]*?)>>',
    caseSensitive: false,
  ).firstMatch(raw);
  if (m != null) return m.group(1)!.trim();
  final loose = RegExp(
    '$tag\\s*[:=]\\s*([^\\n]+)',
    caseSensitive: false,
  ).firstMatch(raw);
  return loose?.group(1)?.trim();
}

/// A single Arabic word from the model (hangman, word chain).
String? parseArabicWord(String raw) {
  final tagged = parseTag(raw, 'word');
  final candidate = tagged ?? raw.trim();
  // first whitespace-separated token that is a clean Arabic word
  for (final tok in candidate.split(RegExp(r'\s+'))) {
    final t = tok.replaceAll(RegExp(r'[^\u0621-\u064A]'), '');
    if (isArabicWord(t)) return t;
  }
  return null;
}

class ParsedTrivia {
  const ParsedTrivia(this.question, this.options, this.answer);
  final String question;
  final List<String> options;
  final int answer;
}

/// <<question …>> <<options أ|ب|ج|د>> <<answer 1-4>>. Null when unusable.
ParsedTrivia? parseTrivia(String raw) {
  final q = parseTag(raw, 'question');
  final optsRaw = parseTag(raw, 'options');
  final ansRaw = parseTag(raw, 'answer');
  if (q == null || optsRaw == null || ansRaw == null) return null;
  final opts = optsRaw
      .split(RegExp(r'[|/]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (opts.length != 4) return null;
  final a = int.tryParse(ansRaw.replaceAll(RegExp(r'[^0-9]'), ''));
  if (a == null || a < 1 || a > 4) return null;
  if (q.length < 5) return null;
  return ParsedTrivia(q, opts, a - 1);
}

class ParsedRiddle {
  const ParsedRiddle(this.riddle, this.answer);
  final String riddle;
  final String answer;
}

/// <<riddle …>> <<answer …>>. Null when unusable.
ParsedRiddle? parseRiddle(String raw) {
  final r = parseTag(raw, 'riddle');
  final a = parseTag(raw, 'answer');
  if (r == null || a == null) return null;
  if (r.length < 5 || a.isEmpty || a.length > 30) return null;
  return ParsedRiddle(r, a);
}

/// The model's yes/no verdict: <<judge نعم>> / <<judge no>>. Null = unclear.
bool? parseJudge(String raw) {
  final t = parseTag(raw, 'judge') ?? raw;
  final n = normalizeArabic(t);
  if (RegExp(r'نعم|yes|صح|true|correct', caseSensitive: false).hasMatch(n)) {
    return true;
  }
  if (RegExp(
    r'(?:^|\s)لا(?:\s|$)|\bno\b|false|خطا|غلط',
    caseSensitive: false,
  ).hasMatch(n)) {
    return false;
  }
  return null;
}

/// A guess in 20 questions: <<guess …>>. Null when the model is still asking.
String? parseGuess(String raw) => parseTag(raw, 'guess');

/// Rock-paper-scissors pick: <<pick حجرة|ورقة|مقص>>. Null when unclear.
String? parseRpsPick(String raw) {
  final t = normalizeArabic(parseTag(raw, 'pick') ?? raw);
  if (t.contains('حجر')) return 'حجرة';
  if (t.contains('ورق')) return 'ورقة';
  if (t.contains('مقص')) return 'مقص';
  return null;
}

/// A fallback hangman word (rotating, not random per call site).
String hangmanFallback(int seed) => kHangmanWords[seed % kHangmanWords.length];

/// A fallback trivia item.
TriviaItem triviaFallback(int seed) => kTriviaBank[seed % kTriviaBank.length];

/// A fallback riddle.
RiddleItem riddleFallback(int seed) => kRiddleBank[seed % kRiddleBank.length];

/// A local chain reply: an unused bank word starting with [letter]
/// (normalized). Null when the bank has none - the user wins the round.
String? chainFallback(String letter, Set<String> used) {
  for (final w in kChainWords) {
    if (firstLetterOf(w) == letter && !used.contains(normalizeArabic(w))) {
      return w;
    }
  }
  return null;
}
