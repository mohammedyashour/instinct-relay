import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/code_ai.dart';
import 'package:instinct_relay/services/code_reply_parser.dart';

void main() {
  test('truncated file (no end) is a suggestion, never a proposal', () {
    final r = parseModelReply('<<file path="a.dart">>\nhalf');
    expect(r.whereType<AiEditProposal>(), isEmpty);
    final s = r.whereType<AiSaveSuggestion>().single;
    expect(s.name, 'a.dart');
    expect(s.maybeIncomplete, isTrue);
  });

  test('screenshot case: tool name=create_html_page then raw html then end', () {
    const raw =
        '<<"tool name="create_html_page>>\n<!DOCTYPE html>\n<html>\n<body><h1>Hi</h1>\n<button>Go</button>\n</body>\n</html>\n<<end>>';
    final r = parseModelReply(raw);
    expect(r.whereType<AiEditProposal>(), isEmpty);
    final s = r.whereType<AiSaveSuggestion>().single;
    expect(s.name, 'index.html');
    expect(s.content.contains('<h1>Hi</h1>'), isTrue);
    expect(s.content.contains('<<end>>'), isFalse);
    expect(s.maybeIncomplete, isFalse);
  });

  test('tool create_* with path and end becomes a proposal', () {
    final r = parseModelReply(
      '<<tool name="create_file" path="a.html">>\n<p>x</p>\n<<end>>',
    );
    final e = r.whereType<AiEditProposal>().single;
    expect(e.path, 'a.html');
    expect(e.newContent, '<p>x</p>');
  });

  test('missing quotes and single bracket', () {
    final r = parseModelReply("<<file path=index.html>\n<p>x</p>\n<<end>>");
    expect(r.whereType<AiEditProposal>().single.path, 'index.html');
    final r2 = parseModelReply("<<file path='b.css'>>\nh1{}\n<end>");
    expect(r2.whereType<AiEditProposal>().single.path, 'b.css');
  });

  test('missing end: closed by the next file block', () {
    final r = parseModelReply(
      '<<file path="a.css">>\nh1{}\n<<file path="b.js">>\nlet x=1;\n<<end>>',
    );
    expect(r.whereType<AiEditProposal>().map((e) => e.path), ['a.css', 'b.js']);
  });

  test('markdown fence with filename hint', () {
    final r = parseModelReply('Here:\n```html index.html\n<p>x</p>\n```\nDone');
    expect(r.whereType<AiEditProposal>().single.path, 'index.html');
    expect(r.whereType<AiText>().map((e) => e.delta), ['Here:', 'Done']);
    final r2 = parseModelReply('**style.css**\n```css\nh1{}\n```');
    expect(r2.whereType<AiEditProposal>().single.path, 'style.css');
  });

  test('fence without name is a suggestion', () {
    final r = parseModelReply('```python\nprint(1)\n```');
    final s = r.whereType<AiSaveSuggestion>().single;
    expect(s.name, 'main.py');
    expect(s.maybeIncomplete, isFalse);
  });

  test('plain talk stays text; raw code without markers is rescued', () {
    expect(
      parseModelReply('تمام، خلصت').whereType<AiText>().single.delta,
      'تمام، خلصت',
    );
    final r = parseModelReply(
      'Sure\n<html>\n<body>\n<p>x</p>\n</body>\n</html>',
    );
    expect(r.whereType<AiSaveSuggestion>().single.name, 'index.html');
    expect(r.whereType<AiText>().single.delta, 'Sure');
  });

  test('plan list parsing', () {
    final l = parsePlanList(
      'Files:\n- index.html: the page\n2. css/style.css - styles\n- ../evil.js\n- index.html',
      valid: (p) => !p.contains('..'),
    );
    expect(l.map((e) => e.path), ['index.html', 'css/style.css']);
    expect(l.first.purpose, 'the page');
  });

  test('helpers', () {
    expect(looksMultiFile('اعمل لي موقع'), isTrue);
    expect(looksMultiFile('add a button'), isFalse);
    expect(paramsFromLabel('Gemma 1B'), 1.0);
    expect(tooSmallForAgent(1.0), isTrue);
    expect(tooSmallForAgent(0), isFalse);
    expect(tooSmallForAgent(4), isFalse);
    expect(tooSmallForAgent(null), isFalse);
  });

  test('checked: readable replies are not flagged', () {
    expect(parseModelReplyChecked('تمام').unreadable, isFalse);
    expect(
      parseModelReplyChecked('<<file path="a.dart">>\nx\n<<end>>').unreadable,
      isFalse,
    );
    // a truncated block rescued as a suggestion still counts as read
    expect(
      parseModelReplyChecked('<<file path="a.dart">>\nhalf').unreadable,
      isFalse,
    );
    // fences alone never count as loose openers
    expect(parseModelReplyChecked('```py\nprint(1)\n```').unreadable, isFalse);
  });

  test('checked: a broken opener makes the whole reply unreadable', () {
    expect(
      parseModelReplyChecked('sure! <<file path="a.dar').unreadable,
      isTrue,
    );
    expect(
      parseModelReplyChecked('text <<tool name="read_file"').unreadable,
      isTrue,
    );
  });

  test('checked: good block plus broken tail is unreadable, discard all', () {
    final r = parseModelReplyChecked(
      '<<file path="a.dart">>\nx\n<<end>>\nand <<file path="b.da',
    );
    expect(r.unreadable, isTrue);
    // the good block was parsed, but the caller must drop it
    expect(r.events.whereType<AiEditProposal>(), isNotEmpty);
  });
}
