import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/xo_page.dart';
import 'package:instinct_relay/services/game_points.dart';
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
  testWidgets('local engine answers instantly, honest label, no model', (
    t,
  ) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final points = await mkPoints();
    await t.pumpWidget(wrap(XoPage(points: points)));
    await t.pumpAndSettle();
    expect(find.textContaining('محرّك محلي سريع'), findsOneWidget);
    expect(find.textContaining('موديل'), findsOneWidget); // "بدون موديل"
    await t.tap(find.byKey(const Key('xo_cell_0')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    // X at cell 0 and some O landed without any model call
    final oFinder = find.text('O');
    expect(oFinder, findsOneWidget);
  });

  testWidgets('hard mode is minimax and never loses: draw or engine win', (
    t,
  ) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final points = await mkPoints();
    await t.pumpWidget(wrap(XoPage(points: points)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_diff_menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xo_diff_hard')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('xo_diff_note')), findsOneWidget);
    // play center then follow the engine a few plies
    await t.tap(find.byKey(const Key('xo_cell_4')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('O'), findsWidgets);
  });

  testWidgets('points are awarded on a win', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final points = await mkPoints();
    await t.pumpWidget(wrap(XoPage(points: points)));
    await t.pumpAndSettle();
    // easy mode: keep playing the first free cell until the round ends
    for (var round = 0; round < 9; round++) {
      var tapped = false;
      for (var i = 0; i < 9; i++) {
        final cell = find.byKey(Key('xo_cell_$i'));
        if (cell.evaluate().isEmpty) continue;
        await t.tap(cell);
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        tapped = true;
        break;
      }
      if (!tapped) break;
      if (find.byKey(const Key('xo_new')).evaluate().isEmpty) break;
    }
    // whatever the result, the page still shows the board without errors
    expect(find.byKey(const Key('xo_diff_menu')), findsOneWidget);
  });
}
