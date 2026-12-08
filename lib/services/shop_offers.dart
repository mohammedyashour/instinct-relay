import 'shop.dart';

/// Daily and random shop offers (the العروض tab). Pure and deterministic:
/// the same local day always gives the same offers on every device, so
/// nothing is stored and nothing needs syncing. Virtual coins only.
///
/// CHANGEABLE tuning (user was not asked, easy to revert):
/// daily offer = one unowned accessory at [kDailyOfferPct] off;
/// random offers = [kRandomOfferCount] other unowned accessories at a
/// percent picked from [kRandomOfferPcts]. All expire at local midnight.
const kDailyOfferPct = 20;
const kRandomOfferCount = 2;
const kRandomOfferPcts = <int>[10, 15, 25, 30];

enum OfferKind { daily, random }

class ShopOffer {
  const ShopOffer({
    required this.item,
    required this.pct,
    required this.kind,
    required this.expiresAt,
  });
  final ShopItem item;
  final int pct;
  final OfferKind kind;

  /// Next local midnight.
  final DateTime expiresAt;

  /// Price after the offer percent.
  int get price => (item.price * (100 - pct)) ~/ 100;
}

int _mix(int v) => (v * 1103515245 + 12345) & 0x7fffffff;

/// Offers for the local day of [now]. Only unowned accessories qualify
/// (games and owned items never appear). Empty when nothing is left.
List<ShopOffer> offersFor(
  DateTime now,
  Set<String> owned, {
  List<ShopItem> catalog = kShopCatalog,
}) {
  final pool = [
    for (final i in catalog)
      if (i.kind == ShopKind.accessory && !owned.contains(i.id)) i,
  ]..sort((a, b) => a.id.compareTo(b.id));
  if (pool.isEmpty) return const [];
  final dayKey = now.year * 10000 + now.month * 100 + now.day;
  final expires = DateTime(now.year, now.month, now.day + 1);
  final used = <int>{};
  int pick(int seed) {
    var idx = _mix(_mix(seed)) % pool.length;
    var guard = 0;
    while (used.contains(idx) && guard < pool.length) {
      idx = (idx + 1) % pool.length;
      guard++;
    }
    return idx;
  }

  final out = <ShopOffer>[];
  final d = pick(dayKey);
  used.add(d);
  out.add(
    ShopOffer(
      item: pool[d],
      pct: kDailyOfferPct,
      kind: OfferKind.daily,
      expiresAt: expires,
    ),
  );
  for (var n = 1; n <= kRandomOfferCount && used.length < pool.length; n++) {
    final i = pick(dayKey + n * 7919);
    used.add(i);
    out.add(
      ShopOffer(
        item: pool[i],
        pct: kRandomOfferPcts[_mix(dayKey * 31 + n) % kRandomOfferPcts.length],
        kind: OfferKind.random,
        expiresAt: expires,
      ),
    );
  }
  return out;
}
