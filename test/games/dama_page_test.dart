import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/dama_page.dart';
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
}
