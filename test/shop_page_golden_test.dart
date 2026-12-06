import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/shop_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shop page playful look', (t) async {
    SharedPreferences.setMockInitialValues({
      'shop_owned_v1': ['acc_cap'],
      'shop_worn_v1': ['acc_cap'],
      'games_points_total_v1': 1240,
    });
    final shop = ShopStore.instance;
    shop.discountPct = 0;
    await shop.load();
    final points = GamePoints();
    await points.load();
    await t.pumpWidget(MaterialApp(home: ShopPage(points: points)));
    await t.pump();
    await expectLater(
      find.byType(ShopPage),
      matchesGoldenFile('goldens/shop_page.png'),
    );
  });
}
