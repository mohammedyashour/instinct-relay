import 'code_ai.dart';

/// Turns a whole model reply into events. Tolerant on purpose: small models
/// often break the file-block format. Anything that clearly is a file becomes
/// a proposal; code with no safe file name becomes a [AiSaveSuggestion].
List<CodeAiEvent> parseModelReply(String raw) =>
    parseModelReplyChecked(raw).events;

class ParsedReply {
  ParsedReply(this.events, this.unreadable);
  final List<CodeAiEvent> events;

  /// True when the reply tried to use blocks but not all of them could be
  /// read. The caller must then discard [events] entirely.
  final bool unreadable;
}

final _looseOpener = RegExp(
  r'''<<\s*["']?\s*(file|tool|delete)\b''',
  caseSensitive: false,
);

/// Like [parseModelReply] but also says when the reply was only half
/// understood (an opener that produced nothing), so nothing runs on it.
ParsedReply parseModelReplyChecked(String raw) {
  final events = _parse(raw);
  final openers = _looseOpener.allMatches(raw).length;
  final produced = events
      .where(
        (e) =>
            e is AiEditProposal ||
            e is AiDeleteProposal ||
            e is AiToolRequest ||
            e is AiSaveSuggestion,
      )
      .length;
  final fenceOnly = openers == 0;
  return ParsedReply(events, !fenceOnly && openers > produced);
}

List<CodeAiEvent> _parse(String raw) {
  final out = <CodeAiEvent>[];
  final text = raw.replaceAll('\r\n', '\n');
  var pos = 0;
  var toolN = 0;
  while (pos <= text.length) {
    final m = _opener.firstMatchAfter(text, pos);
    if (m == null) {
      _prose(text.substring(pos), out);
      break;
    }
    _prose(text.substring(pos, m.start), out);
    final kind = m.group(1)!.toLowerCase();
    final attrs = _attrs(m.group(2) ?? '');
    final selfClosed = (m.group(3) ?? '').isNotEmpty;
    if (kind == 'delete') {
      final p = _pathAttr(attrs, m.group(2) ?? '');
      if (p != null) out.add(AiDeleteProposal(p));
      pos = m.end;
      continue;
    }
    final name = (attrs['name'] ?? '').toLowerCase();
    if (kind == 'tool' && (name == 'read_file' || name == 'list_files')) {
      attrs.remove('name');
      out.add(AiToolRequest('t${++toolN}', name, attrs));
      pos = m.end;
      continue;
    }
    if (selfClosed) {
      pos = m.end; // an unknown self-closing tool: nothing to write
      continue;
    }
    // file-like block: body runs to a closer, the next opener, or the end
    final start = m.end;
    final c = _closer.firstMatchAfter(text, start);
    final o = _opener.firstMatchAfter(text, start);
    int endIdx;
    var closed = true;
    if (c != null && (o == null || c.start <= o.start)) {
      endIdx = c.start;
      pos = c.end;
    } else if (o != null) {
      endIdx = o.start;
      pos = o.start;
    } else {
      endIdx = text.length;
      pos = text.length + 1;
      closed = false;
    }
    final body = _cleanBody(text.substring(start, endIdx));
    if (body.trim().isEmpty) continue;
    final path = _pathAttr(attrs, m.group(2) ?? '');
    if (path != null && closed) {
      out.add(AiEditProposal(path, body));
    } else {
      out.add(AiSaveSuggestion(path ?? inferFileName(body), body, !closed));
    }
  }
  return out;
}

final _opener = RegExp(
  r'''<<\s*["']?\s*(file|tool|delete)\b([^<>]*?)(/?)>{1,2}''',
  caseSensitive: false,
);
final _closer = RegExp(
  r'<{1,2}\s*/?\s*end\s*>{1,2}|<<\s*/\s*file\s*>>',
  caseSensitive: false,
);
final _attrRe = RegExp(
  r'''(\w+)\s*=\s*(?:"([^"]*)"?|'([^']*)'?|([^\s"'/>]+))''',
);

extension on RegExp {
  RegExpMatch? firstMatchAfter(String s, int from) {
    if (from > s.length) return null;
    for (final m in allMatches(s, from)) {
      return m;
    }
    return null;
  }
}

Map<String, String> _attrs(String s) => {
  for (final m in _attrRe.allMatches(s))
    m.group(1)!.toLowerCase(): (m.group(2) ?? m.group(3) ?? m.group(4) ?? '')
        .trim(),
};

final _bareName = RegExp(r'''["']?([\w\-./]+\.[A-Za-z0-9]{1,6})["']?''');

String? _pathAttr(Map<String, String> a, String rawAttrs) {
  for (final k in const ['path', 'file', 'filename', 'name']) {
    final v = a[k];
    if (v != null && v.contains('.') && !v.contains(' ')) return v;
  }
  final b = _bareName.firstMatch(rawAttrs);
  return b?.group(1);
}

String _cleanBody(String b) {
  var s = b;
  if (s.startsWith('\n')) s = s.substring(1);
  s = s.replaceAll(RegExp(r'\s+$'), '');
  // body wrapped in a markdown fence
  final f = RegExp(r'^```[^\n]*\n([\s\S]*?)\n?```$').firstMatch(s.trim());
  if (f != null) s = f.group(1)!;
  s = s.replaceAll(_closer, '');
  return s.replaceAll(RegExp(r'\s+$'), '');
}

final _fence = RegExp(r'```([^\n]*)\n([\s\S]*?)(```|$)');
final _nameLine = RegExp(
  r'^[#*\s`>_-]*(?:file(?:name)?\s*[:=]\s*)?([\w\-./]+\.[A-Za-z0-9]{1,6})[`*:\s]*$',
  caseSensitive: false,
);

void _prose(String s, List<CodeAiEvent> out) {
  var rest = s
      .replaceAll(_closer, '')
      .replaceAll(RegExp(r'<<[^<>\n]{0,60}>>'), '');
  var pos = 0;
  for (final m in _fence.allMatches(rest)) {
    _plain(rest.substring(pos, m.start), out);
    final info = (m.group(1) ?? '').trim();
    final code = (m.group(2) ?? '').replaceAll(RegExp(r'\s+$'), '');
    final closed = (m.group(3) ?? '') == '```';
    pos = m.end;
    if (code.trim().isEmpty) continue;
    String? name;
    for (final tok in info.split(RegExp(r'\s+'))) {
      if (tok.contains('.') && RegExp(r'^[\w\-./]+$').hasMatch(tok)) name = tok;
    }
    if (name == null) {
      final before = rest.substring(0, m.start).trimRight().split('\n');
      if (before.isNotEmpty) {
        name = _nameLine.firstMatch(before.last.trim())?.group(1);
      }
    }
    if (name == null) {
      final first = code.split('\n').first;
      name = RegExp(r'^(?:<!--|//|#|/\*)\s*([\w\-./]+\.[A-Za-z0-9]{1,6})')
          .firstMatch(first.trim())
          ?.group(1);
    }
    if (name != null && closed) {
      out.add(AiEditProposal(name, code));
    } else {
      out.add(AiSaveSuggestion(name ?? inferFileName(code), code, !closed));
    }
  }
  _plain(rest.substring(pos), out);
}

/// Prose that is not inside any block: plain text, or raw code to rescue.
void _plain(String s, List<CodeAiEvent> out) {
  final t = s.trim();
  if (t.isEmpty) return;
  final h = RegExp(r'<!doctype html|<html', caseSensitive: false).firstMatch(t);
  if (h != null) {
    final endM = RegExp(
      r'</html\s*>',
      caseSensitive: false,
    ).firstMatch(t.substring(h.start));
    final codeEnd = endM == null ? t.length : h.start + endM.end;
    final before = t.substring(0, h.start).trim();
    final after = t.substring(codeEnd).trim();
    if (before.isNotEmpty) out.add(AiText(before));
    out.add(
      AiSaveSuggestion(
        'index.html',
        t.substring(h.start, codeEnd),
        endM == null,
      ),
    );
    if (after.isNotEmpty) out.add(AiText(after));
    return;
  }
  final lines = t.split('\n').where((l) => l.trim().isNotEmpty).toList();
  if (lines.length >= 4) {
    final code = lines.where(_codeLike).length;
    if (code / lines.length >= 0.6) {
      out.add(AiSaveSuggestion(inferFileName(t), t, false));
      return;
    }
  }
  out.add(AiText(t));
}

bool _codeLike(String l) {
  final t = l.trim();
  return RegExp(r'^</?[a-zA-Z!]').hasMatch(t) ||
      RegExp(r'[{};]$').hasMatch(t) ||
      RegExp(
        r'^(def|class|import|from|function|const|let|var|return|#include|public|void)\b',
      ).hasMatch(t);
}

/// Best guess of a file name from its content. Always a suggestion, never
/// applied without the user.
String inferFileName(String c) {
  final t = c.trimLeft().toLowerCase();
  if (t.startsWith('<!doctype html') || t.startsWith('<html'))
    return 'index.html';
  if (t.startsWith('{') || t.startsWith('[')) return 'data.json';
  if (RegExp(r'^import .*(flutter|dart:)|void main\(').hasMatch(t) ||
      t.contains('statelesswidget'))
    return 'main.dart';
  if (RegExp(r'^(def |import |from \w+ import|print\()').hasMatch(t) ||
      t.contains('\ndef '))
    return 'main.py';
  if (RegExp(r'^[.#a-z][\w\-.#\s,>:]*\{').hasMatch(t) &&
      t.contains(':') &&
      !t.contains('function'))
    return 'style.css';
  if (t.contains('function ') ||
      t.contains('console.') ||
      t.contains('const ') ||
      t.contains('document.'))
    return 'script.js';
  if (t.startsWith('<')) return 'index.html';
  return 'file.txt';
}

class PlanItem {
  PlanItem(this.path, this.purpose);
  final String path;
  final String purpose;
  String status = 'wait'; // wait | doing | done | failed
}

/// Reads "- index.html: the page" style lists. Max 6 valid, unique paths.
List<PlanItem> parsePlanList(String text, {bool Function(String)? valid}) {
  final out = <PlanItem>[];
  final seen = <String>{};
  final re = RegExp(
    r'^\s*(?:[-*\u2022]|\d+[.)])?\s*`?(\w[\w\-./]*\.[A-Za-z0-9]{1,6})`?\s*[:\-\u2013]?\s*(.*)$',
  );
  for (final l in text.split('\n')) {
    final m = re.firstMatch(l.trim());
    if (m == null) continue;
    final p = m.group(1)!;
    if (valid != null && !valid(p)) continue;
    if (!seen.add(p)) continue;
    out.add(PlanItem(p, (m.group(2) ?? '').trim()));
    if (out.length >= 6) break;
  }
  return out;
}

/// Does the request look like a multi-file project?
bool looksMultiFile(String t) {
  final s = t.toLowerCase();
  return RegExp(
    r'project|website|web site|app\b|game|multiple|files|مشروع|موقع|تطبيق|لعبة|ملفات|متجر|صفحات',
  ).hasMatch(s);
}

/// Parameters in billions from a label like "Gemma 1B"; null when unknown.
double? paramsFromLabel(String label) {
  final m = RegExp(
    r'(\d+(?:\.\d+)?)\s*b\b',
    caseSensitive: false,
  ).firstMatch(label);
  return m == null ? null : double.tryParse(m.group(1)!);
}

/// True when a model is too small for agent mode (<= 1.5B). 0/null = unknown.
bool tooSmallForAgent(double? paramsB) =>
    paramsB != null && paramsB > 0 && paramsB <= 1.5;
