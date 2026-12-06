import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/hangman_page.dart';
import 'package:instinct_relay/screens/games/riddles_page.dart';
import 'package:instinct_relay/screens/games/rps_page.dart';
import 'package:instinct_relay/screens/games/trivia_page.dart';
import 'package:instinct_relay/screens/games/twenty_q_page.dart';
import 'package:instinct_relay/screens/games/word_chain_page.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/games/game_brain.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<GamePoints> mkPoints() async {
  SharedPreferences.setMockInitialValues({});
  GameCoins.shared.debugReset();
  await GameCoins.shared.load();
  final p = GamePoints();
  await p.load();
  return p;
}

Widget wrap(Widget w) => MaterialApp(
  theme: ThemeData(extensions: [RelayPalette.dark]),
  home: w,
);

void bigSurface(WidgetTester t) {
  t.view.physicalSize = const Size(900, 3600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('hangman: model word, letter guesses, win pays out', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([const GameReply.ok('<<word قمر>>')]);
    await t.pumpWidget(
      wrap(
        HangmanPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('hm_slot_0')), findsOneWidget);
    expect(find.byKey(const Key('hm_slot_2')), findsOneWidget);
    for (final l in ['ق', 'م', 'ر']) {
      await t.tap(find.byKey(Key('hm_letter_$l')));
      await t.pumpAndSettle();
    }
    expect(find.textContaining('ربحت! +15'), findsOneWidget);
    expect(GameCoins.shared.balance, 15);
    expect(points.winsOf('hangman'), 1);
  });

  testWidgets('hangman: model fails twice, local bank announced', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('???'),
      const GameReply.fail('تعذّر'),
    ]);
    await t.pumpWidget(
      wrap(
        HangmanPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('قائمة محلية'), findsOneWidget);
    expect(find.byKey(const Key('hm_slot_0')), findsOneWidget);
  });

  testWidgets('trivia: fallback question, correct answer earns points', (
    t,
  ) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('broken'),
      const GameReply.ok('still broken'),
    ]);
    await t.pumpWidget(
      wrap(
        TriviaPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('بنك محلي'), findsOneWidget);
    // bank item 0: correct option is index 0 (الجزائر)
    await t.tap(find.byKey(const Key('trivia_opt_0')));
    await t.pump(const Duration(seconds: 1)); // the between-questions delay
    await t.pumpAndSettle();
    expect(GameCoins.shared.balance, 5);
    expect(points.winsOf('trivia'), 1);
  });

  testWidgets('word chain: validation, model reply, wrong-letter rejection', (
    t,
  ) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('<<word هدهد>>'),
      const GameReply.ok('<<word باب>>'),
    ]);
    await t.pumpWidget(
      wrap(
        WordChainPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('chain_input')), 'شجرة');
    await t.tap(find.byKey(const Key('chain_send')));
    await t.pumpAndSettle();
    expect(find.text('هدهد'), findsOneWidget);
    expect(GameCoins.shared.balance, 2);
    // wrong starting letter is rejected without calling the model
    await t.enterText(find.byKey(const Key('chain_input')), 'قلم');
    await t.tap(find.byKey(const Key('chain_send')));
    await t.pumpAndSettle();
    expect(find.textContaining('لازم تبدأ بحرف'), findsOneWidget);
    expect(brain.calls, 1);
    // correct letter goes through and the model replies again
    await t.enterText(find.byKey(const Key('chain_input')), 'دب');
    await t.tap(find.byKey(const Key('chain_send')));
    await t.pumpAndSettle();
    expect(find.text('باب'), findsOneWidget);
    expect(brain.calls, 2);
    expect(GameCoins.shared.balance, 4);
  });

  testWidgets('riddles: bank fallback, local match solves', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.fail('x'),
      const GameReply.fail('x'),
    ]);
    await t.pumpWidget(
      wrap(
        RiddlesPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('بنك محلي'), findsOneWidget);
    // bank riddle 0 answer is مشط
    await t.enterText(find.byKey(const Key('riddle_input')), 'المشط');
    await t.tap(find.byKey(const Key('riddle_check')));
    await t.pumpAndSettle();
    expect(find.textContaining('صحيح! +10'), findsOneWidget);
    expect(GameCoins.shared.balance, 10);
  });

  testWidgets('rps: user rock beats model scissors', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([const GameReply.ok('<<pick مقص>>')]);
    await t.pumpWidget(
      wrap(
        RpsPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('rps_حجرة')));
    await t.pumpAndSettle();
    expect(find.textContaining('جولتك'), findsOneWidget);
    expect(find.text('أنت 1 — 0 الموديل'), findsOneWidget);
  });

  testWidgets('20 questions: wrong final guess means the user wins', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('هل هو حيوان؟'),
      const GameReply.ok('<<guess قطة>>'),
    ]);
    await t.pumpWidget(
      wrap(
        TwentyQPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('هل هو حيوان؟'), findsOneWidget);
    await t.tap(find.byKey(const Key('tq_ans_نعم')));
    await t.pumpAndSettle();
    expect(find.textContaining('تخميني: قطة'), findsOneWidget);
    await t.tap(find.byKey(const Key('tq_ans_لا')));
    await t.pumpAndSettle();
    expect(find.textContaining('ربحت! +20'), findsOneWidget);
    expect(GameCoins.shared.balance, 20);
  });
}
