import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:instinct_relay/services/shop_offers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day = DateTime(2026, 12, 8, 14, 30);

  test('same day gives the same offers, expiring at local midnight', () {
    final a = offersFor(day, {});
    final b = offersFor(DateTime(2026, 12, 8, 1), {});
    expect([for (final o in a) o.item.id], [for (final o in b) o.item.id]);
    expect([for (final o in a) o.pct], [for (final o in b) o.pct]);
    expect(a.first.kind, OfferKind.daily);
    expect(a.first.pct, kDailyOfferPct);
    expect(a.first.expiresAt, DateTime(2026, 12, 9));
    expect(a.length, 1 + kRandomOfferCount);
  });

  test('no duplicates, only unowned accessories, valid percents', () {
    for (var d = 1; d <= 28; d++) {
      final owned = <String>{'acc_cap'};
      final o = offersFor(DateTime(2026, 12, d), owned);
      final ids = [for (final x in o) x.item.id];
      expect(ids.toSet().length, ids.length);
      for (final x in o) {
        expect(x.item.kind, ShopKind.accessory);
        expect(owned.contains(x.item.id), isFalse);
        if (x.kind == OfferKind.random) {
          expect(kRandomOfferPcts, contains(x.pct));
        }
        expect(x.price, lessThan(x.item.price));
      }
    }
  });

  test('empty when everything is owned, short when few are left', () {
    final all = {for (final i in kShopCatalog) i.id};
    expect(offersFor(day, all), isEmpty);
    final left = Set<String>.from(all)..remove('acc_cap');
    final o = offersFor(day, left);
    expect(o.length, 1);
    expect(o.first.item.id, 'acc_cap');
  });

  test('buyAtOffer charges the offer price and keeps a bigger chest discount',
      () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final shop = ShopStore.instance;
    shop.owned.clear();
    shop.worn.clear();
    shop.discountPct = 0;
    final cap = kShopCatalog.firstWhere((i) => i.id == 'acc_cap'); // 400
    expect(await shop.buyAtOffer(cap, 20), isFalse); // no coins
    await GameCoins.shared.grant(1000);
    expect(await shop.buyAtOffer(cap, 20), isTrue);
    expect(GameCoins.shared.balance, 1000 - 320);
    expect(shop.isOwned('acc_cap'), isTrue);
    // chest discount 30 beats offer 10 and is consumed
    shop.discountPct = 30;
    final sun = kShopCatalog.firstWhere((i) => i.id == 'acc_sunglasses'); // 300
    expect(await shop.buyAtOffer(sun, 10), isTrue);
    expect(GameCoins.shared.balance, 1000 - 320 - 210);
    expect(shop.discountPct, 0);
    // chest discount 10 loses to offer 25 and is kept
    shop.discountPct = 10;
    final scarf = kShopCatalog.firstWhere((i) => i.id == 'acc_scarf'); // 500
    expect(await shop.buyAtOffer(scarf, 25), isTrue);
    expect(GameCoins.shared.balance, 1000 - 320 - 210 - 375);
    expect(shop.discountPct, 10);
  });
}
