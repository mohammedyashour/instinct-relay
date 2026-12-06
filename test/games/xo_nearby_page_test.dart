import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/xo_nearby_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('nearby XO setup shows host/join and the honesty note', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: XoNearbyPage(points: GamePoints()),
      ),
    );
    await t.pump();
    expect(find.byKey(const Key('nearby_honesty')), findsOneWidget);
    expect(find.byKey(const Key('nearby_host')), findsOneWidget);
    expect(find.byKey(const Key('nearby_join')), findsOneWidget);
  });
}
