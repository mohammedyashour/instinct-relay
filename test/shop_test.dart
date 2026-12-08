import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/fox_attachments.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('spend fails when short and deducts when enough', () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final p = GamePoints();
    await p.load();
    expect(await GameCoins.shared.spend(100), isFalse);
    await GameCoins.shared.grant(500);
    expect(await GameCoins.shared.spend(300), isTrue);
    expect(GameCoins.shared.balance, 200);
    expect(await GameCoins.shared.spend(201), isFalse);
  });

  test('buy persists ownership and refuses without balance', () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    final p = GamePoints();
    await p.load();
    final cap = kShopCatalog.firstWhere((i) => i.id == 'acc_cap');
    expect(await shop.buy(cap, p), isFalse); // no points
    await GameCoins.shared.grant(400);
    expect(await shop.buy(cap, p), isTrue);
    expect(GameCoins.shared.balance, 0);
    expect(shop.isOwned('acc_cap'), isTrue);
    expect(shop.wornPainterIds, contains(11)); // worn by default
    // a fresh load keeps the purchase
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('shop_owned_v1'), contains('acc_cap'));
    await shop.toggleWorn('acc_cap');
    expect(shop.wornPainterIds, isNot(contains(11)));
  });

  test('memory game is a catalog game item at 1500', () {
    final m = kShopCatalog.firstWhere((i) => i.id == 'game_memory');
    expect(m.kind, ShopKind.game);
    expect(m.price, 1500);
  });

  test('chest tiers are priced below the average accessory price', () {
    final acc = kShopCatalog.where((i) => i.kind == ShopKind.accessory).toList();
    final avg = acc.fold<int>(0, (s, i) => s + i.price) / acc.length;
    for (final t in kChestCatalog) {
      expect(t.price, lessThan(avg));
    }
  });

  test('rollChest picks outfit, points and discount by the roll', () {
    final t = kChestCatalog.first; // surprise: 50/35/15
    final unowned = kShopCatalog
        .where((i) => i.kind == ShopKind.accessory)
        .toList();
    // r1 = 0.1 -> first 10% of the wheel -> outfit
    final outfit = rollChest(t, unowned, 0.1, 0.0, 0.0);
    expect(outfit.kind, ChestRewardKind.outfit);
    expect(outfit.item!.id, unowned.first.id);
    // r1 = 0.6 -> into the points band (50%..85%)
    final points = rollChest(t, unowned, 0.6, 0.0, 0.5);
    expect(points.kind, ChestRewardKind.points);
    expect(points.points, inInclusiveRange(t.pointsMin, t.pointsMax));
    // r1 = 0.95 -> discount band
    final disc = rollChest(t, unowned, 0.95, 0.0, 0.0);
    expect(disc.kind, ChestRewardKind.discount);
    expect(disc.discountPct, t.discountPct);
    // outfit roll with everything owned falls back to points
    final fallback = rollChest(t, const [], 0.1, 0.0, 0.5);
    expect(fallback.kind, ChestRewardKind.points);
  });

  test('treasure chest prefers expensive accessories', () {
    final t = kChestCatalog[1]; // treasure
    final unowned = kShopCatalog
        .where((i) => i.kind == ShopKind.accessory)
        .toList();
    for (var r2 = 0.0; r2 < 1.0; r2 += 0.05) {
      final r = rollChest(t, unowned, 0.1, r2, 0.0);
      expect(r.kind, ChestRewardKind.outfit);
      expect(r.item!.price, greaterThanOrEqualTo(500));
    }
  });

  test('buyChest spends, applies reward, and refuses when short', () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    final p = GamePoints();
    await p.load();
    final tier = kChestCatalog.first;
    expect(await shop.buyChest(tier, p), isNull); // no points
    await GameCoins.shared.grant(1000);
    final reward = await shop.buyChest(tier, p);
    expect(reward, isNotNull);
    expect(GameCoins.shared.balance, greaterThanOrEqualTo(650)); // spent 350, maybe got some back
    switch (reward!.kind) {
      case ChestRewardKind.outfit:
        expect(shop.isOwned(reward.item!.id), isTrue);
      case ChestRewardKind.points:
        expect(GameCoins.shared.balance, 650 + reward.points);
      case ChestRewardKind.discount:
        expect(shop.discountPct, reward.discountPct);
    }
  });

  test('chest discount lowers the next buy and is consumed', () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 50;
    final p = GamePoints();
    await p.load();
    await GameCoins.shared.grant(1000);
    final cap = kShopCatalog.firstWhere((i) => i.id == 'acc_cap'); // 400
    expect(shop.priceFor(cap), 200);
    expect(await shop.buy(cap, p), isTrue);
    expect(GameCoins.shared.balance, 800);
    expect(shop.discountPct, 0);
    // next buy is full price again
    final scarf = kShopCatalog.firstWhere((i) => i.id == 'acc_scarf'); // 500
    expect(await shop.buy(scarf, p), isTrue);
    expect(GameCoins.shared.balance, 300);
  });

  test('new C2 items are in the catalog at the design prices', () {
    for (final e in {
      'acc_wizard_hat': 900,
      'acc_flame_halo': 1800,
      'acc_golden_crown': 2500,
    }.entries) {
      final i = kShopCatalog.firstWhere((x) => x.id == e.key);
      expect(i.price, e.value);
      expect(i.kind, ShopKind.accessory);
      expect(kShopAttachmentIds[e.key], isNotNull);
    }
    expect(rarityForPrice(1800), ItemRarity.epic);
    expect(rarityForPrice(2500), ItemRarity.legendary);
  });

  test('one worn item per slot; 3D attachment ids follow worn + owned',
      () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    final p = GamePoints();
    await p.load();
    await GameCoins.shared.grant(5000);
    final cap = kShopCatalog.firstWhere((i) => i.id == 'acc_cap');
    final hat = kShopCatalog.firstWhere((i) => i.id == 'acc_wizard_hat');
    final halo = kShopCatalog.firstWhere((i) => i.id == 'acc_flame_halo');
    expect(await shop.buy(cap, p), isTrue);
    expect(shop.wornAttachmentIds, {'cap_blue_star'});
    expect(await shop.buy(hat, p), isTrue); // replaces the cap
    expect(shop.worn.contains('acc_cap'), isFalse);
    expect(shop.wornAttachmentIds, {'acc_wizard_hat'});
    expect(await shop.buy(halo, p), isTrue); // halo has its own slot
    expect(shop.wornAttachmentIds, {'acc_wizard_hat', 'acc_flame_halo'});
    await shop.toggleWorn('acc_cap'); // owned: swaps back, hat comes off
    expect(shop.wornAttachmentIds, {'cap_blue_star', 'acc_flame_halo'});
    // not owned -> never mounted, even if listed as worn
    shop.owned.remove('acc_flame_halo');
    expect(shop.wornAttachmentIds, {'cap_blue_star'});
  });

  test('every shop attachment id is registered with a GLB asset', () {
    for (final id in kShopAttachmentIds.values) {
      expect(FoxAttachments.byId(id), isNotNull, reason: id);
    }
  });
}
