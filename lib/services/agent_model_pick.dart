import 'code_reply_parser.dart';

/// An installed (downloaded, on-device) chat model. Never an online model.
class InstalledLlm {
  InstalledLlm(this.key, this.label, this.paramsB, this.sizeBytes);
  final String key;
  final String label;

  /// Billions of parameters, 0 when unknown.
  final double paramsB;
  final double sizeBytes;
}

double _num(Object? v) =>
    v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);

double _paramsFromKey(String key) {
  final m = RegExp(
    r'(?:^|_)(\d+(?:\.\d+)?)b$',
    caseSensitive: false,
  ).firstMatch(key);
  return m == null ? 0 : double.tryParse(m.group(1)!) ?? 0;
}

/// Installed chat models from modelsState()['models'].
List<InstalledLlm> parseInstalledLlms(Map<String, dynamic> modelsState) {
  final out = <InstalledLlm>[];
  for (final e in (modelsState['models'] as List?) ?? const []) {
    if (e is! Map) continue;
    final cat = e['category']?.toString();
    if (cat != 'chat' && cat != 'code') continue;
    if (e['installed'] != true) continue;
    // The native side takes the model id (coder7), not the download key (ai:coder7).
    final idv = e['id']?.toString() ?? '';
    final key = idv.isNotEmpty ? idv : (e['key']?.toString() ?? '');
    if (key.isEmpty) continue;
    final label = e['label']?.toString() ?? key;
    var p = 0.0;
    for (final k in const ['paramsB', 'params_b', 'paramsBillions']) {
      p = _num(e[k]);
      if (p > 0) break;
    }
    if (p <= 0) p = _paramsFromKey(key);
    if (p <= 0) p = paramsFromLabel(label) ?? 0;
    var size = 0.0;
    for (final k in const ['sizeBytes', 'bytes', 'size']) {
      size = _num(e[k]);
      if (size > 0) break;
    }
    out.add(InstalledLlm(key, label, p, size));
  }
  return out;
}

/// Largest installed model by params, then file size (no ceiling). Null when
/// sizes are all unknown (never guess).
InstalledLlm? largestInstalled(List<InstalledLlm> l) {
  final known = l.where((m) => m.paramsB > 0 || m.sizeBytes > 0).toList();
  if (known.isEmpty) return null;
  known.sort((a, b) {
    final c = b.paramsB.compareTo(a.paramsB);
    return c != 0 ? c : b.sizeBytes.compareTo(a.sizeBytes);
  });
  return known.first;
}

/// Auto-default ceiling: bigger models may not run well on a phone, so they
/// are only ever suggested, never picked by default.
const kAgentDefaultMaxParamsB = 8.0;

/// Coding models the agent prefers, in priority order (v147 catalog).
const kAgentCoderPriority = ['coder7', 'coder15'];

/// Never auto-picked for the agent: long think blocks break the strict file
/// format. Stays available for manual use.
const kAgentNeverAutoKeys = {'r1qwen7'};

bool isCoderModel(String key) => kAgentCoderPriority.contains(key);

/// The best installed coding model, by [kAgentCoderPriority] order.
InstalledLlm? installedCoder(List<InstalledLlm> l) {
  for (final k in kAgentCoderPriority) {
    for (final m in l) {
      if (m.key == k) return m;
    }
  }
  return null;
}

/// Largest installed model that is within the default ceiling. Models with
/// unknown size are not considered (cannot verify the ceiling).
InstalledLlm? largestWithinCeiling(List<InstalledLlm> l) => largestInstalled([
  for (final m in l)
    if (m.paramsB > 0 && m.paramsB <= kAgentDefaultMaxParamsB) m,
]);

/// An installed model above the ceiling, offered as a suggestion only.
InstalledLlm? oversizedSuggestion(List<InstalledLlm> l) {
  final big = largestInstalled([
    for (final m in l)
      if (m.paramsB > kAgentDefaultMaxParamsB) m,
  ]);
  return big;
}

/// Agent mode default: the user's explicit pick if still installed, else the
/// best installed coding model, else the largest installed chat model within
/// the ceiling, else the model chosen for chat (if installed). Never
/// auto-picks [kAgentNeverAutoKeys].
InstalledLlm? pickAgentModel(
  List<InstalledLlm> installed, {
  String? userKey,
  String? chatKey,
}) {
  InstalledLlm? byKey(String? k) {
    if (k == null) return null;
    for (final m in installed) {
      if (m.key == k) return m;
    }
    return null;
  }

  return byKey(userKey) ??
      installedCoder(installed) ??
      largestWithinCeiling([
        for (final m in installed)
          if (!kAgentNeverAutoKeys.contains(m.key)) m,
      ]) ??
      byKey(chatKey);
}

/// What to offer after an unreadable reply: an installed coding model the
/// agent is not using, else an installed model strictly larger than
/// [current]. Never suggests [kAgentNeverAutoKeys].
InstalledLlm? largerThan(List<InstalledLlm> installed, String? currentKey) {
  final pool = [
    for (final m in installed)
      if (m.key != currentKey && !kAgentNeverAutoKeys.contains(m.key)) m,
  ];
  final coder = installedCoder(pool);
  if (coder != null) return coder;
  final big = largestInstalled(pool);
  if (big == null) return null;
  InstalledLlm? cur;
  for (final m in installed) {
    if (m.key == currentKey) cur = m;
  }
  if (cur == null) return big;
  if (big.key == cur.key) return null;
  final bigger =
      big.paramsB > cur.paramsB ||
      (big.paramsB == cur.paramsB && big.sizeBytes > cur.sizeBytes);
  return bigger ? big : null;
}
