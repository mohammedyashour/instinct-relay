import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/xo_nearby_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('nearby XO setup look', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: XoNearbyPage(points: GamePoints()),
      ),
    );
    await t.pump();
    await expectLater(
      find.byType(XoNearbyPage),
      matchesGoldenFile('../goldens/xo_nearby_setup.png'),
    );
  });
}
