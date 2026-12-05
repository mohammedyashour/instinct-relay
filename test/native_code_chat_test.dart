import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/code_ai.dart';
import 'package:instinct_relay/services/native_code_chat.dart';

List<CodeAiEvent> run(List<String> chunks) {
  final p = CodeStreamParser();
  return [for (final c in chunks) ...p.feed(c), ...p.finish()];
}

String show(List<CodeAiEvent> es) => es
    .map(
      (e) => switch (e) {
        AiText() => 'T(${e.delta})',
        AiEditProposal() => 'F(${e.path}|${e.newContent})',
        AiDeleteProposal() => 'D(${e.path})',
        AiToolRequest() => 'X(${e.tool},${e.args})',
        AiError() => 'E',
        AiDone() => 'done',
        AiSaveSuggestion() => 'S',
        AiProgress() => 'P',
        AiUnreadable() => 'U',
      },
    )
    .join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('file block split across chunks at every position', () {
    const full = 'hi <<file path="a/b.dart">>\nint x;\nint y;\n<<end>> bye';
    for (var i = 1; i < full.length; i++) {
      final r = run([full.substring(0, i), full.substring(i)]);
      final txt = r.whereType<AiText>().map((e) => e.delta).join(' ');
      expect(txt, 'hi bye', reason: 'split $i');
      final f = r.whereType<AiEditProposal>().single;
      expect(f.path, 'a/b.dart');
      expect(f.newContent, 'int x;\nint y;', reason: 'split $i');
    }
  });

  test('delete and tool tags', () {
    final r = run([
      '<<del',
      'ete path="x.dart"/>><<tool name="read_file" pa',
      'th="y.dart"/>>',
    ]);
    expect(r.whereType<AiDeleteProposal>().single.path, 'x.dart');
    final t = r.whereType<AiToolRequest>().single;
    expect(t.tool, 'read_file');
    expect(t.args, {'path': 'y.dart'});
  });

  test('code containing << is kept inside file', () {
    final r = run(['<<file path="a.dart">>\nvar a = 1 << 2;\n<<end>>']);
    expect(r.whereType<AiEditProposal>().single.newContent, 'var a = 1 << 2;');
  });

  test('backend end to end with fake native side', () async {
    const ch = MethodChannel('test/codeai');
    final bridge = NativeCodeAiBridge(ch);
    Map? started;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (c) async {
          if (c.method == 'codeAiStart') {
            started = Map.from(c.arguments as Map);
            final id = started!['id'];
            Future(() async {
              await bridge.handle(
                MethodCall('codeAiEvent', {
                  'id': id,
                  'kind': 'text',
                  'delta': 'ok <<file path="a.dart">>\nx',
                }),
              );
              await bridge.handle(
                MethodCall('codeAiEvent', {
                  'id': id,
                  'kind': 'text',
                  'delta': '\n<<end>>',
                }),
              );
              await bridge.handle(
                MethodCall('codeAiEvent', {
                  'id': id,
                  'kind': 'done',
                  'full': '',
                }),
              );
            });
            return true;
          }
          return null;
        });
    final be = NativeCodeChatBackend(label: 'm', channel: ch, bridge: bridge);
    final ev = await be.send([
      const CodeAiMessage('user', 'hi'),
      const CodeAiMessage('tool', 'abc'),
    ], plan: true).toList();
    expect(ev.whereType<AiEditProposal>().single.newContent, 'x');
    expect(ev.last, isA<AiDone>());
    expect(started!['roles'], ['user', 'user']);
    expect(
      (started!['system'] as String).contains('read-only, propose only'),
      isTrue,
    );
    expect(started!['maxTokens'], 1024);
    expect(started!.containsKey('model'), isFalse);
  });

  test('no model ready gives error, no fallback', () async {
    const ch = MethodChannel('test/codeai2');
    final bridge = NativeCodeAiBridge(ch);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (c) async => false);
    final be = NativeCodeChatBackend(label: 'm', channel: ch, bridge: bridge);
    final ev = await be.send([
      const CodeAiMessage('user', 'hi'),
    ], plan: false).toList();
    expect(ev.single, isA<AiError>());
    expect(be.isCloud, isFalse);
  });

  test('broken opener makes finish unreadable; raw is kept whole', () {
    const raw = 'sure <<file path="a.dar';
    final r = run([raw]);
    final u = r.whereType<AiUnreadable>().single;
    expect(u.raw, raw);
    expect(r.whereType<AiEditProposal>(), isEmpty);
  });

  test('well-formed reply is never unreadable', () {
    final r = run(['<<file path="a.dart">>\nx\n<<end>>']);
    expect(r.whereType<AiUnreadable>(), isEmpty);
    expect(r.whereType<AiEditProposal>().single.path, 'a.dart');
  });

  test('modelKey is sent to the native side when set', () async {
    const ch = MethodChannel('test/codeai3');
    final bridge = NativeCodeAiBridge(ch);
    Map? started;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (c) async {
          if (c.method == 'codeAiStart') {
            started = Map.from(c.arguments as Map);
            final id = started!['id'];
            Future(() async {
              await bridge.handle(
                MethodCall('codeAiEvent', {
                  'id': id,
                  'kind': 'done',
                  'full': '',
                }),
              );
            });
            return true;
          }
          return null;
        });
    final be = NativeCodeChatBackend(
      label: 'm',
      channel: ch,
      bridge: bridge,
      modelKey: 'qwen3_8b',
    );
    final ev = await be.send([
      const CodeAiMessage('user', 'hi'),
    ], plan: false).toList();
    expect(ev.last, isA<AiDone>());
    expect(started!['model'], 'qwen3_8b');
  });
}
