import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/shop_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shop shows chests with odds and refuses a chest when short', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    final points = GamePoints();
    await tester.pumpWidget(
      MaterialApp(home: ShopPage(points: points)),
    );
    // FanakMascot animates forever, so pump fixed steps instead of settle.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.byKey(const Key('shop_balance')), findsOneWidget);
    expect(find.byKey(const Key('shop_chest_chest_surprise')), findsOneWidget);
    expect(find.byKey(const Key('shop_chest_chest_treasure')), findsOneWidget);
    // odds are shown on the card
    expect(find.textContaining('زي عشوائي'), findsWidgets);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_no_money')), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // no balance: opening a chest shows the not-enough note
    await tester.tap(find.byKey(const Key('shop_chest_buy_chest_surprise')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_note')), findsOneWidget);
    expect(find.byKey(const Key('chest_reward_dialog')), findsNothing);
  });
}
