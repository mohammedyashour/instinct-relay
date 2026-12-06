import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/chess_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('chess page shows honest label, license note, and selects e2', (
    t,
  ) async {
    // Tall surface so the whole page (board included) is on screen; the old
    // test's taps silently missed the off-screen cells, hiding a real bug.
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: ChessPage(points: GamePoints()),
      ),
    );
    expect(find.byKey(const Key('chess_honesty')), findsOneWidget);
    expect(find.byKey(const Key('chess_license')), findsOneWidget);
    expect(find.byKey(const Key('chess_board')), findsOneWidget);

    await t.tap(find.byKey(const Key('chess_cell_e2')));
    await t.pump();
    // selection must actually happen: target dots appear, no error note
    expect(find.byIcon(Icons.circle), findsWidgets);
    expect(find.textContaining('صار خطأ'), findsNothing);

    // e4 is a highlighted target; tapping it plays the move
    await t.tap(find.byKey(const Key('chess_cell_e4')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('صار خطأ'), findsNothing);
    expect(find.byKey(const Key('chess_turn')), findsOneWidget);
  });
}
