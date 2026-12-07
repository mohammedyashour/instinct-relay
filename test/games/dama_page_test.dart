import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/dama_page.dart';
import 'package:instinct_relay/services/games/dama_logic.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('dama page shows honest label, board, and user can select', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: DamaPage(points: GamePoints()),
      ),
    );
    expect(find.byKey(const Key('dama_honesty')), findsOneWidget);
    expect(find.byKey(const Key('dama_board')), findsOneWidget);
    await t.tap(find.byKey(const Key('dama_cell_44')));
    await t.pump();
    expect(find.byKey(const Key('dama_turn')), findsOneWidget);
  });

  testWidgets('forced capture: tapping a king explains why it cannot move', (
    t,
  ) async {
    // The user's on-device position: two white kings on row 0, a black man
    // on (4,0) directly above a white man on (5,0) with (3,0) empty.
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final b = List<int>.filled(64, 0);
    b[2] = 2;
    b[3] = 2;
    b[4 * 8] = -1;
    b[5 * 8] = 1;
    b[6 * 8 + 4] = 1;
    b[1 * 8 + 4] = -1;
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: DamaPage(points: GamePoints(), initialGame: DamaGame.of(b)),
      ),
    );
    // Persistent hint while a capture is mandatory.
    expect(find.byKey(const Key('dama_note')), findsOneWidget);
    await t.tap(find.byKey(const Key('dama_cell_2')));
    await t.pump();
    expect(find.textContaining('إطار ذهبي'), findsOneWidget);
    expect(find.textContaining('القلاع'), findsOneWidget);
    // The man that must capture still gets its move.
    await t.tap(find.byKey(const Key('dama_cell_40')));
    await t.pump();
    expect(find.textContaining('القلاع'), findsNothing);
  });

  testWidgets('gold frame sits on the capturing piece only', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final b = List<int>.filled(64, 0);
    b[2] = 2;
    b[3] = 2;
    b[4 * 8] = -1;
    b[5 * 8] = 1;
    b[6 * 8 + 4] = 1;
    b[1 * 8 + 4] = -1;
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: DamaPage(points: GamePoints(), initialGame: DamaGame.of(b)),
      ),
    );
    Border? borderOf(int i) {
      final c = t.widget<Container>(
        find.descendant(
          of: find.byKey(Key('dama_cell_$i')),
          matching: find.byType(Container),
        ).first,
      );
      return (c.decoration as BoxDecoration).border as Border?;
    }

    final gold = borderOf(40)!;
    expect(gold.top.width, 2.5);
    expect(gold.top.color, RelayPalette.dark.amber);
    for (final i in [2, 3, 52, 12]) {
      expect(borderOf(i)!.top.width, 0.5, reason: 'cell $i has no gold frame');
    }
  });
}
