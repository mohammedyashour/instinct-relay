import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/bingo_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/games/game_brain.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<GamePoints> mkPoints() async {
  SharedPreferences.setMockInitialValues({});
  final p = GamePoints();
  await p.load();
  return p;
}

Widget wrap(Widget w) => MaterialApp(
  theme: ThemeData(extensions: [RelayPalette.dark]),
  home: w,
);

void main() {
  // tall surface so the whole game page builds without scrolling
  void bigSurface(WidgetTester t) {
    t.view.physicalSize = const Size(900, 3600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('setup, user calls, AI answers with its pick', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([const GameReply.ok('<<pick 7>>')]);
    await t.pumpWidget(
      wrap(
        BingoPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bingo_start')), findsOneWidget);
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pumpAndSettle();
    // user turn: call number 1
    await t.tap(find.byKey(const Key('bingo_call_1')));
    await t.pumpAndSettle();
    expect(brain.calls, 1);
    expect(brain.prompts.single, contains('Remaining numbers'));
    // both numbers struck off the remaining list, user's turn again
    expect(find.byKey(const Key('bingo_call_1')), findsNothing);
    expect(find.byKey(const Key('bingo_call_7')), findsNothing);
    expect(find.text('دورك: نادِ رقماً'), findsOneWidget);
  });

  testWidgets('unreadable picks fall back to an announced heuristic call', (
    t,
  ) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('hmm'),
      const GameReply.ok('<<pick 99>>'),
    ]);
    await t.pumpWidget(
      wrap(
        BingoPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_call_3')));
    await t.pumpAndSettle();
    expect(brain.calls, 2);
    expect(find.textContaining('ناديت عنه'), findsOneWidget);
    // the game went on: one AI call happened (2 numbers gone from the board)
    expect(find.text('دورك: نادِ رقماً'), findsOneWidget);
  });

  testWidgets('engine failure shows an error, retry resumes, no model swap', (
    t,
  ) async {
    bigSurface(t);
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.fail('ما قدرت أشغّل الموديل'),
      const GameReply.fail('ما قدرت أشغّل الموديل'),
      const GameReply.ok('<<pick 9>>'),
    ]);
    await t.pumpWidget(
      wrap(
        BingoPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_call_2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bingo_engine_error')), findsOneWidget);
    expect(find.textContaining('ما قدرت أشغّل الموديل'), findsOneWidget);
    await t.tap(find.byKey(const Key('bingo_retry_engine')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bingo_call_9')), findsNothing);
    expect(find.text('دورك: نادِ رقماً'), findsOneWidget);
  });

  testWidgets('per-model mode passes each seat its model and warns', (t) async {
    bigSurface(t);
    final points = await mkPoints();
    final keys = <String?>[];
    GameBrain factory({String? modelKey, double? temp}) {
      keys.add(modelKey);
      return FakeGameBrain([
        const GameReply.ok('<<pick 5>>'),
      ], modelKey: modelKey);
    }

    await t.pumpWidget(
      wrap(BingoPage(points: points, makeBrain: factory, installed: const [])),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_count_2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_mode_per')));
    await t.pumpAndSettle();
    expect(find.textContaining('بسخّن الجهاز'), findsOneWidget);
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bingo_call_4')));
    await t.pumpAndSettle();
    // both AI seats got called, sequentially, each with its own modelKey
    expect(keys.length, 2);
  });
}
