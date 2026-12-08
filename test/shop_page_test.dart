import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/shop_page.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shop shows chests with odds and refuses a chest when short', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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
    expect(find.byKey(const Key('shop_closet_empty')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('shop_no_money')));
    expect(find.byKey(const Key('shop_no_money')), findsOneWidget);

    // outfits tab: rarity pills, no games
    await tester.tap(find.byKey(const Key('shop_tab_1')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_rarity_acc_cap')), findsOneWidget);
    expect(find.byKey(const Key('shop_rarity_game_memory')), findsNothing);
    expect(find.byKey(const Key('shop_item_game_memory')), findsNothing);

    // offers tab: memory game lives here
    await tester.tap(find.byKey(const Key('shop_tab_2')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_item_game_memory')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shop_tab_0')));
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


  testWidgets('tapping an item opens a preview before buying', (tester) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final points = GamePoints();
    await tester.pumpWidget(
      MaterialApp(home: ShopPage(points: points)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    await tester.tap(find.byKey(const Key('shop_tab_1')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.tap(find.byKey(const Key('shop_item_acc_cap')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_preview_dialog')), findsOneWidget);
    // Zero balance: the preview says what is still needed.
    expect(find.byKey(const Key('shop_preview_state')), findsOneWidget);
    expect(find.textContaining('باقي'), findsWidgets);
    await tester.tap(find.text('إغلاق'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('shop_preview_dialog')), findsNothing);
  });

  testWidgets('buy button state is obvious: enabled when affordable', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final points = GamePoints();
    await points.load();
    await GameCoins.shared.grant(500);
    await tester.pumpWidget(
      MaterialApp(home: ShopPage(points: points)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    await tester.tap(find.byKey(const Key('shop_tab_1')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    // The button carries the price so the enabled state is unmissable.
    expect(find.text('اشتري · 400 🪙'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shop_buy_acc_cap')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(GameCoins.shared.balance, 100);
    expect(GameCoins.shared.earned, 500, reason: 'spending never lowers earned');
    expect(GameCoins.shared.spent, 400);
    expect(find.byKey(const Key('shop_wear_acc_cap')), findsOneWidget);
  });
}
