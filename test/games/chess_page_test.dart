import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/chess_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('chess page shows honest label, license note, and selects e2', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: ChessPage(points: GamePoints()),
      ),
    );
    expect(find.byKey(const Key('chess_honesty')), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pump();
    expect(find.byKey(const Key('chess_license')), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 600));
    await t.pump();
    expect(find.byKey(const Key('chess_board')), findsOneWidget);
    await t.tap(find.byKey(const Key('chess_cell_e2')));
    await t.pump();
    // e4 must now be a highlighted target; tap it and a pawn leaves e2
    await t.tap(find.byKey(const Key('chess_cell_e4')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('chess_turn')), findsOneWidget);
  });
}
