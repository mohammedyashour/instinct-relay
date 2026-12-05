import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/agent_model_pick.dart';

InstalledLlm m(String key, String label, double p, [double size = 0]) =>
    InstalledLlm(key, label, p, size);

void main() {
  test('parseInstalledLlms keeps only installed chat models', () {
    final l = parseInstalledLlms({
      'models': [
        {
          'key': 'qwen3_8b',
          'label': 'Qwen 3 8B',
          'category': 'chat',
          'installed': true,
          'paramsB': 8.0,
        },
        {
          'key': 'img_1',
          'label': 'Img',
          'category': 'image',
          'installed': true,
        },
        {
          'key': 'not_inst',
          'label': 'Gemma 4B',
          'category': 'chat',
          'installed': false,
        },
        {
          'key': 'no_params',
          'label': 'Mystery',
          'category': 'chat',
          'installed': true,
        },
      ],
    });
    expect(l.map((e) => e.key), ['qwen3_8b', 'no_params']);
    expect(l.first.paramsB, 8.0);
    expect(l.last.paramsB, 0);
  });

  test('params come from paramsB, then the key, then the label', () {
    final l = parseInstalledLlms({
      'models': [
        {
          'key': 'gemma3_4b',
          'label': 'Gemma',
          'category': 'chat',
          'installed': true,
        },
        {
          'key': 'custom',
          'label': 'Phi 3.5B mini',
          'category': 'chat',
          'installed': true,
        },
      ],
    });
    expect(l[0].paramsB, 4.0);
    expect(l[1].paramsB, 3.5);
  });

  test('largestInstalled: by params then size; null when all unknown', () {
    expect(largestInstalled([m('a', 'A', 0, 0), m('b', 'B', 0, 0)]), isNull);
    expect(
      largestInstalled([m('a', 'A', 4, 100), m('b', 'B', 8, 50)])!.key,
      'b',
    );
    // equal params fall back to file size
    expect(
      largestInstalled([m('a', 'A', 4, 100), m('b', 'B', 4, 200)])!.key,
      'b',
    );
    // unknown params but known size still counts
    expect(
      largestInstalled([m('a', 'A', 0, 300), m('b', 'B', 0, 100)])!.key,
      'a',
    );
  });

  test('default pick caps at 8B; bigger is only a suggestion', () {
    final l = [
      m('small', 'S 2B', 2),
      m('mid', 'M 8B', 8),
      m('huge', 'H 14B', 14),
    ];
    expect(pickAgentModel(l)!.key, 'mid');
    expect(largestWithinCeiling(l)!.key, 'mid');
    expect(oversizedSuggestion(l)!.key, 'huge');
  });

  test('user pick wins when installed; a stale pick falls back', () {
    final l = [m('a', 'A 2B', 2), m('b', 'B 4B', 4)];
    expect(pickAgentModel(l, userKey: 'a')!.key, 'a');
    expect(pickAgentModel(l, userKey: 'gone')!.key, 'b');
  });

  test('falls back to the chat model when every size is unknown', () {
    final l = [m('a', 'A', 0, 0), m('chat1', 'C', 0, 0)];
    expect(largestWithinCeiling(l), isNull);
    expect(pickAgentModel(l, chatKey: 'chat1')!.key, 'chat1');
    expect(pickAgentModel(l), isNull);
  });

  test('largerThan finds a strictly bigger installed model', () {
    final l = [m('a', 'A 2B', 2), m('b', 'B 4B', 4)];
    expect(largerThan(l, 'a')!.key, 'b');
    expect(largerThan(l, 'b'), isNull);
    expect(largerThan(l, 'gone')!.key, 'b');
    expect(largerThan([m('x', 'X', 0, 0)], 'x'), isNull);
  });

  test('coding models win over bigger chat models, in priority order', () {
    final l = [m('qwen3_8b', 'Qwen 8B', 8), m('coder7', 'Coder 7B', 7)];
    expect(pickAgentModel(l)!.key, 'coder7');
    final l2 = [m('qwen3_8b', 'Qwen 8B', 8), m('coder15', 'Coder 1.5B', 1.5)];
    expect(pickAgentModel(l2)!.key, 'coder15');
    final both = [m('coder15', 'Coder 1.5B', 1.5), m('coder7', 'Coder 7B', 7)];
    expect(pickAgentModel(both)!.key, 'coder7');
    // the user pick still wins over a coding model
    expect(pickAgentModel(both, userKey: 'coder15')!.key, 'coder15');
  });

  test('r1qwen7 is never auto-picked, even when it is the largest', () {
    final l = [m('r1qwen7', 'R1 Qwen 7B', 7), m('gemma3_4b', 'Gemma 4B', 4)];
    expect(pickAgentModel(l)!.key, 'gemma3_4b');
    expect(pickAgentModel([m('r1qwen7', 'R1 Qwen 7B', 7)]), isNull);
    // and never offered as the retry suggestion
    expect(largerThan(l, 'gemma3_4b'), isNull);
  });

  test('retry suggestion prefers a coding model the agent is not using', () {
    final l = [m('gemma3_4b', 'Gemma 4B', 4), m('coder7', 'Coder 7B', 7)];
    expect(largerThan(l, 'gemma3_4b')!.key, 'coder7');
    // nothing bigger/better to offer once the coder model is in use
    expect(largerThan(l, 'coder7'), isNull);
  });

  test('catalog entries with category code count as installed models', () {
    final l = parseInstalledLlms({
      'models': [
        {
          'key': 'coder7',
          'label': 'Qwen2.5-Coder 7B',
          'category': 'code',
          'installed': true,
          'paramsB': 7.0,
        },
      ],
    });
    expect(l.single.key, 'coder7');
    expect(isCoderModel(l.single.key), isTrue);
    expect(isCoderModel('qwen3_8b'), isFalse);
  });
}
