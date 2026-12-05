/// Tolerant parsers for the tiny structured answers games ask from the
/// model. The model gets one retry with a nudge; after that the caller
/// falls back honestly (never a broken move).

/// A cell the model picked for XO. Accepts <<move 5>>, <<move r,c>>,
/// move: 5, "cell 5", or a bare digit 1-9. Returns 0-based index or null.
int? parseXoMove(String raw) {
  final tagged = RegExp(
    r'<<\s*move\s+(\d)\s*(?:,\s*(\d)\s*)?>>',
    caseSensitive: false,
  ).firstMatch(raw);
  if (tagged != null) {
    if (tagged.group(2) != null) {
      final r = int.parse(tagged.group(1)!);
      final c = int.parse(tagged.group(2)!);
      if (r >= 1 && r <= 3 && c >= 1 && c <= 3) return (r - 1) * 3 + (c - 1);
      return null;
    }
    final n = int.parse(tagged.group(1)!);
    return n >= 1 && n <= 9 ? n - 1 : null;
  }
  final loose = RegExp(
    r'(?:move|cell|play)\s*[:=]?\s*(\d)\b',
    caseSensitive: false,
  ).firstMatch(raw);
  if (loose != null) {
    final n = int.parse(loose.group(1)!);
    return n >= 1 && n <= 9 ? n - 1 : null;
  }
  final bare = RegExp(r'^\s*(\d)\s*$').firstMatch(raw);
  if (bare != null) {
    final n = int.parse(bare.group(1)!);
    return n >= 1 && n <= 9 ? n - 1 : null;
  }
  return null;
}

/// A number the model called in Bingo. Accepts <<pick 17>>, pick: 17,
/// "call 17", or a bare number inside 1-25. Returns the number or null.
int? parseBingoPick(String raw, int max) {
  int? ok(int n) => n >= 1 && n <= max ? n : null;
  final tagged = RegExp(
    r'<<\s*pick\s+(\d{1,2})\s*>>',
    caseSensitive: false,
  ).firstMatch(raw);
  if (tagged != null) return ok(int.parse(tagged.group(1)!));
  final loose = RegExp(
    r'(?:pick|call|number)\s*[:=]?\s*(\d{1,2})\b',
    caseSensitive: false,
  ).firstMatch(raw);
  if (loose != null) return ok(int.parse(loose.group(1)!));
  final bare = RegExp(r'^\s*(\d{1,2})\s*$').firstMatch(raw);
  if (bare != null) return ok(int.parse(bare.group(1)!));
  return null;
}
