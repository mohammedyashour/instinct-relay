import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/link_token.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <Map>[];
  setUp(() {
    calls.clear();
    LinkToken.reset();
    LinkToken.trail.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.instinct.relay/app'),
            (c) async {
      calls.add(Map.from(c.arguments as Map));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return {'ok': true, 'blob': 'b${calls.length}'};
    });
  });

  test('passes caller tag', () async {
    await LinkToken.issue('dialog_init');
    expect(calls.single['from'], 'dialog_init');
    expect(calls.single['action'], 'link');
  });
  test('concurrent and quick repeat calls issue once', () async {
    final a = LinkToken.issue('a');
    final b = LinkToken.issue('b');
    expect((await a)['blob'], (await b)['blob']);
    final c = await LinkToken.issue('c');
    expect(c['blob'], 'b1');
    expect(calls.length, 1);
    expect(LinkToken.trail.map((e) => e.reused), [false, true, true]);
  });
  test('force issues a replacement', () async {
    await LinkToken.issue('a');
    final r = await LinkToken.issue('rot', force: true);
    expect(r['blob'], 'b2');
    expect(calls.length, 2);
  });
}
