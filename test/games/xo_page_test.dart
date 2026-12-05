import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/xo_page.dart';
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
  testWidgets('model move lands on the board after the user plays', (t) async {
    final points = await mkPoints();
    final brain = FakeGameBrain([const GameReply.ok('<<move 5>>')]);
    await t.pumpWidget(
      wrap(
        XoPage(
          points: points,
          makeBrain: ({String? modelKey, double? temp}) => brain,
          modelLabel: 'Gemma 4B',
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Gemma 4B'), findsOneWidget);
    await t.tap(find.byKey(const Key('xo_cell_0')));
    await t.pumpAndSettle();
    expect(brain.calls, 1);
    expect(brain.prompts.single, contains('Board'));
    // X at cell 0, O at cell 4 (move 5)
    expect(find.text('X'), findsOneWidget);
    expect(find.text('O'), findsOneWidget);
  });

  testWidgets('win awards points once and shows the note', (t) async {
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('<<move 4>>'),
      const GameReply.ok('<<move 5>>'),
    ]);
    await t.pumpWidget(
      wrap(XoPage(points: points, makeBrain: ({String? modelKey, double? temp}) => brain)),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_cell_0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_cell_1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_cell_2')));
    await t.pumpAndSettle();
    expect(find.textContaining('ربحت! +10'), findsOneWidget);
    expect(points.total, 10);
    expect(points.winsOf('xo:easy'), 1);
  });

  testWidgets('two unreadable replies -> announced fallback, game continues', (
    t,
  ) async {
    final points = await mkPoints();
    final brain = FakeGameBrain([
      const GameReply.ok('لا أفهم'),
      const GameReply.ok('???'),
    ]);
    await t.pumpWidget(
      wrap(XoPage(points: points, makeBrain: ({String? modelKey, double? temp}) => brain)),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_cell_0')));
    await t.pumpAndSettle();
    expect(brain.calls, 2);
    expect(find.textContaining('ما قدر يلعب'), findsOneWidget);
    expect(find.text('O'), findsOneWidget); // fallback move landed
  });

  testWidgets('hard mode plays locally, model never called', (t) async {
    final points = await mkPoints();
    final brain = FakeGameBrain([const GameReply.ok('<<move 5>>')]);
    await t.pumpWidget(
      wrap(XoPage(points: points, makeBrain: ({String? modelKey, double? temp}) => brain)),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_diff_hard')));
    await t.pumpAndSettle();
    expect(find.textContaining('minimax'), findsOneWidget);
    await t.tap(find.byKey(const Key('xo_cell_0')));
    await t.pumpAndSettle();
    expect(brain.calls, 0);
    expect(find.text('O'), findsOneWidget);
  });
}
