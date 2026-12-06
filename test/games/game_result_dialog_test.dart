import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/widgets/game_result_dialog.dart';

Future<void> _openResult(
  WidgetTester tester, {
  required GameOutcome outcome,
  int stars = 3,
  int points = 50,
  VoidCallback? onRematch,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showGameResult(
                context,
                outcome: outcome,
                stars: stars,
                points: points,
                gameEmoji: '⭕',
                onRematch: onRematch,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('win: celebration title, three stars, points chip', (
    tester,
  ) async {
    await _openResult(tester, outcome: GameOutcome.win);
    expect(find.byKey(const Key('game_result_dialog')), findsOneWidget);
    expect(find.text('مبروك الفوز!'), findsOneWidget);
    expect(find.text('⭐'), findsNWidgets(3));
    expect(find.text('☆'), findsNothing);
    expect(find.text('+50 نقطة 🪙'), findsOneWidget);
  });

  testWidgets('win with 2 stars fills exactly two', (tester) async {
    await _openResult(tester, outcome: GameOutcome.win, stars: 2);
    expect(find.text('⭐'), findsNWidgets(2));
    expect(find.text('☆'), findsOneWidget);
  });

  testWidgets('loss: honest title, no points chip, encouragement', (
    tester,
  ) async {
    await _openResult(tester, outcome: GameOutcome.loss, stars: 0, points: 0);
    expect(find.text('خسرت هالجولة'), findsOneWidget);
    expect(find.byKey(const Key('game_result_points')), findsNothing);
    expect(find.text('جرّب مرة ثانية، بتقدر!'), findsOneWidget);
  });

  testWidgets('draw: draw title and its points', (tester) async {
    await _openResult(tester, outcome: GameOutcome.draw, stars: 1, points: 5);
    expect(find.text('تعادل!'), findsOneWidget);
    expect(find.text('+5 نقطة 🪙'), findsOneWidget);
  });

  testWidgets('rematch button pops and fires the callback', (tester) async {
    var rematches = 0;
    await _openResult(
      tester,
      outcome: GameOutcome.win,
      onRematch: () => rematches++,
    );
    await tester.tap(find.byKey(const Key('game_result_rematch')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(rematches, 1);
    expect(find.byKey(const Key('game_result_dialog')), findsNothing);
  });
}
