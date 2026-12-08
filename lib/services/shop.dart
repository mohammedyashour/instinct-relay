import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_coins.dart';
import 'game_points.dart';

/// The points shop: game points buy mascot accessories and unlock games.
/// Local only, no real money ever. Owned items persist on device.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.price,
    required this.kind,
  });
  final String id;
  final String name;
  final int price;
  final ShopKind kind;

  /// Rarity derived from the coin price (see [rarityForPrice]).
  ItemRarity get rarity => rarityForPrice(price);
}

enum ShopKind { accessory, game }

/// Mascot accessory painter ids (drawn by FanakMascot when worn).
const kShopAccessoryPainterIds = {
  'acc_sunglasses': 10,
  'acc_cap': 11,
  'acc_scarf': 12,
  'acc_headphones': 13,
  'acc_backpack': 14,
};

/// Shop accessory id -> 3D fox attachment id (see FoxAttachments). Items
/// without an entry (headphones, backpack) keep their 2D look only.
const kShopAttachmentIds = {
  'acc_sunglasses': 'sunglasses_aviator',
  'acc_cap': 'cap_blue_star',
  'acc_scarf': 'scarf_striped',
  'acc_wizard_hat': 'acc_wizard_hat',
  'acc_flame_halo': 'acc_flame_halo',
  'acc_golden_crown': 'acc_golden_crown',
};

/// Body slot of each wearable shop item: one worn item per slot, so two hats
/// never stack. Items not listed (headphones, backpack) do not conflict.
const kShopSlots = {
  'acc_cap': 'head',
  'acc_wizard_hat': 'head',
  'acc_golden_crown': 'head',
  'acc_flame_halo': 'halo',
  'acc_sunglasses': 'eyes',
  'acc_scarf': 'neck',
};

const kShopCatalog = <ShopItem>[
  ShopItem(
    id: 'acc_sunglasses',
    name: 'نظارة شمسية',
    price: 300,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_cap',
    name: 'قبعة بيسبول',
    price: 400,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_scarf',
    name: 'وشاح أخضر',
    price: 500,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_headphones',
    name: 'سماعات رأس',
    price: 650,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_backpack',
    name: 'حقيبة ظهر',
    price: 800,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_wizard_hat',
    name: 'قبعة ساحر',
    price: 900,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_flame_halo',
    name: 'هالة لهب',
    price: 1800,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'acc_golden_crown',
    name: 'تاج ذهبي',
    price: 2500,
    kind: ShopKind.accessory,
  ),
  ShopItem(
    id: 'game_memory',
    name: 'لعبة الذاكرة',
    price: 1500,
    kind: ShopKind.game,
  ),
];

/// What a mystery chest can drop.
enum ChestRewardKind { outfit, points, discount }

/// The reward one chest opening produced.
class ChestReward {
  const ChestReward._(
    this.kind, {
    this.item,
    this.points = 0,
    this.discountPct = 0,
  });

  factory ChestReward.outfit(ShopItem item) =>
      ChestReward._(ChestRewardKind.outfit, item: item);
  factory ChestReward.points(int points) =>
      ChestReward._(ChestRewardKind.points, points: points);
  factory ChestReward.discount(int pct) =>
      ChestReward._(ChestRewardKind.discount, discountPct: pct);

  final ChestRewardKind kind;
  final ShopItem? item;
  final int points;
  final int discountPct;
}

/// A buyable mystery chest tier. Weights are relative; the card shows the
/// rough odds in plain Arabic so the gamble stays honest.
class ChestTier {
  const ChestTier({
    required this.id,
    required this.name,
    required this.emoji,
    required this.price,
    required this.outfitWeight,
    required this.pointsWeight,
    required this.discountWeight,
    required this.pointsMin,
    required this.pointsMax,
    required this.discountPct,
    required this.preferExpensive,
    required this.oddsText,
  });

  final String id;
  final String name;
  final String emoji;
  final int price;
  final int outfitWeight;
  final int pointsWeight;
  final int discountWeight;
  final int pointsMin;
  final int pointsMax;
  final int discountPct;

  /// When true, the outfit drop prefers accessories priced 500+.
  final bool preferExpensive;

  /// Rough odds shown on the card, e.g. "50% زي · 35% عملات · 15% خصم".
  final String oddsText;
}

/// PLACEHOLDER box economy (user: tune together after the first try). Every
/// price, weight, coin range, discount percent and the gift mix below is a
/// placeholder. Swap values here only; the opening sequence reads nothing
/// else. Rarity thresholds for prizes live in RewardRarityConfig
/// (box_sequence.dart); box model per tier in kBoxAssetForTier.
///
/// Average accessory price is 530; both chests sit under it so opening one
/// is a fun points gamble that is roughly fair on average.
const kChestCatalog = <ChestTier>[
  ChestTier(
    id: 'chest_surprise',
    name: 'صندوق المفاجآت',
    emoji: '🎁',
    price: 350,
    outfitWeight: 50,
    pointsWeight: 35,
    discountWeight: 15,
    pointsMin: 100,
    pointsMax: 350,
    discountPct: 30,
    preferExpensive: false,
    oddsText: '50% زي عشوائي · 35% عملات راجعة (100–350) · 15% خصم 30%',
  ),
  ChestTier(
    id: 'chest_treasure',
    name: 'صندوق الكنز',
    emoji: '🌟',
    price: 500,
    outfitWeight: 65,
    pointsWeight: 25,
    discountWeight: 10,
    pointsMin: 200,
    pointsMax: 500,
    discountPct: 50,
    preferExpensive: true,
    oddsText: '65% زي عشوائي (غالباً غالي) · 25% عملات (200–500) · 10% خصم 50%',
  ),
];

/// Pure chest roll, testable. [r1] picks the reward kind, [r2] the outfit,
/// [r3] the points amount; each in [0,1). An outfit roll with nothing left
/// to win falls back to points.
ChestReward rollChest(
  ChestTier tier,
  List<ShopItem> unowned,
  double r1,
  double r2,
  double r3,
) {
  final totalW = tier.outfitWeight + tier.pointsWeight + tier.discountWeight;
  var pick = (r1 * totalW).floor();
  if (pick >= totalW) pick = totalW - 1;
  if (pick < tier.outfitWeight) {
    if (unowned.isNotEmpty) {
      var pool = unowned;
      if (tier.preferExpensive) {
        final pricey = unowned.where((i) => i.price >= 500).toList();
        if (pricey.isNotEmpty) pool = pricey;
      }
      var i = (r2 * pool.length).floor();
      if (i >= pool.length) i = pool.length - 1;
      return ChestReward.outfit(pool[i]);
    }
    pick = tier.outfitWeight; // nothing to wear: convert to points
  }
  if (pick < tier.outfitWeight + tier.pointsWeight) {
    final span = tier.pointsMax - tier.pointsMin + 1;
    var v = (r3 * span).floor();
    if (v >= span) v = span - 1;
    return ChestReward.points(tier.pointsMin + v);
  }
  return ChestReward.discount(tier.discountPct);
}

class ShopStore extends ChangeNotifier {
  ShopStore._();
  static final ShopStore instance = ShopStore._();
  static const _key = 'shop_owned_v1';
  static const _wornKey = 'shop_worn_v1';
  static const _discountKey = 'shop_discount_v1';
  static const _shipSkinsKey = 'shop_ship_skins_v1';
  static const _shipSkinKey = 'shop_ship_skin_v1';
  static const _atKey = 'shop_w_at_v1';

  /// Time (ms) of the last local change to worn / skin / discount. Server keeps the newest.
  int changedAt = 0;

  final Set<String> owned = {};
  final Set<String> worn = {
    'acc_sunglasses',
    'acc_cap',
    'acc_scarf',
    'acc_headphones',
    'acc_backpack',
  };

  /// Ship skins unlocked by naval win streaks (cosmetic, synced with the
  /// wardrobe) and the one in use. 'ship_default' is always available.
  final Set<String> shipSkins = {'ship_default'};
  String shipSkin = 'ship_default';

  /// Percent off the next catalog purchase, won from a chest. Not for chests.
  int discountPct = 0;

  bool _loaded = false;

  bool isOwned(String id) => owned.contains(id);

  /// Price after any active chest discount.
  int priceFor(ShopItem item) =>
      discountPct > 0 ? (item.price * (100 - discountPct)) ~/ 100 : item.price;

  /// 3D attachment ids for the worn, owned shop items, at most one per slot
  /// (first in catalog order wins if the stored state has two).
  Set<String> get wornAttachmentIds {
    final usedSlots = <String>{};
    final out = <String>{};
    for (final item in kShopCatalog) {
      if (!worn.contains(item.id) || !owned.contains(item.id)) continue;
      final att = kShopAttachmentIds[item.id];
      if (att == null) continue;
      final slot = kShopSlots[item.id];
      if (slot != null && !usedSlots.add(slot)) continue;
      out.add(att);
    }
    return out;
  }

  /// Wear [id]; any other worn item in the same slot comes off.
  void _wear(String id) {
    final slot = kShopSlots[id];
    if (slot != null) {
      worn.removeWhere((w) => w != id && kShopSlots[w] == slot);
    }
    worn.add(id);
  }

  /// Painter ids of the accessories currently worn.
  Set<int> get wornPainterIds => {
    for (final id in worn)
      if (owned.contains(id) && kShopAccessoryPainterIds.containsKey(id))
        kShopAccessoryPainterIds[id]!,
  };

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    owned
      ..clear()
      ..addAll(p.getStringList(_key) ?? const []);
    worn
      ..clear()
      ..addAll(p.getStringList(_wornKey) ?? const []);
    discountPct = p.getInt(_discountKey) ?? 0;
    shipSkins
      ..clear()
      ..add('ship_default')
      ..addAll(p.getStringList(_shipSkinsKey) ?? const []);
    shipSkin = p.getString(_shipSkinKey) ?? 'ship_default';
    if (!shipSkins.contains(shipSkin)) shipSkin = 'ship_default';
    changedAt = p.getInt(_atKey) ?? 0;
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save({bool stamp = true}) async {
    final p = await SharedPreferences.getInstance();
    if (stamp) changedAt = DateTime.now().millisecondsSinceEpoch;
    await p.setInt(_atKey, changedAt);
    await p.setStringList(_key, owned.toList());
    await p.setStringList(_wornKey, worn.toList());
    await p.setInt(_discountKey, discountPct);
    await p.setStringList(_shipSkinsKey, shipSkins.toList());
    await p.setString(_shipSkinKey, shipSkin);
  }

  static final _idRe = RegExp(r'^[a-z0-9_]{1,48}$');

  /// Wardrobe block for the account sync (JSON). Null until the store has loaded.
  String? toSyncJson() {
    if (!_loaded) return null;
    return jsonEncode({
      'owned': owned.where(_idRe.hasMatch).toList(),
      'worn': worn.where(_idRe.hasMatch).toList(),
      'skins': shipSkins.where(_idRe.hasMatch).toList(),
      'skin': shipSkin,
      'discount': discountPct.clamp(0, 90),
      'at': changedAt,
    });
  }

  /// Adopts the server's merged wardrobe: owned and skins only grow, worn / skin /
  /// discount follow whichever side changed last.
  Future<void> adoptSyncJson(String? json) async {
    if (json == null || !_loaded) return;
    try {
      final m = jsonDecode(json);
      if (m is! Map) return;
      List<String> ids(Object? v) => [
        for (final x in (v is List ? v : const []))
          if (x is String && _idRe.hasMatch(x)) x,
      ];
      final before = toSyncJson();
      owned.addAll(ids(m['owned']));
      shipSkins
        ..add('ship_default')
        ..addAll(ids(m['skins']));
      final at = (m['at'] is num) ? (m['at'] as num).toInt() : 0;
      if (at > changedAt) {
        worn
          ..clear()
          ..addAll(ids(m['worn']));
        final sk = m['skin'];
        if (sk is String && shipSkins.contains(sk)) shipSkin = sk;
        final d = m['discount'];
        if (d is num) discountPct = d.toInt().clamp(0, 90);
        changedAt = at;
      }
      if (toSyncJson() != before) {
        notifyListeners();
        await _save(stamp: false);
      }
    } catch (_) {}
  }

  Future<void> unlockShipSkin(String id) async {
    await load();
    if (shipSkins.add(id)) {
      notifyListeners();
      await _save();
    }
  }

  Future<void> selectShipSkin(String id) async {
    await load();
    if (!shipSkins.contains(id)) return;
    shipSkin = id;
    notifyListeners();
    await _save();
  }

  /// Buy [item] with game points, applying any active chest discount.
  /// False when the balance is short.
  Future<bool> buy(ShopItem item, GamePoints points) async {
    await load();
    if (owned.contains(item.id)) return true;
    if (!await GameCoins.shared.spend(priceFor(item))) return false;
    owned.add(item.id);
    if (item.kind == ShopKind.accessory) _wear(item.id);
    if (discountPct > 0) discountPct = 0;
    notifyListeners();
    await _save();
    return true;
  }

  /// Buy [item] at an offer percent. It does not stack with a chest discount:
  /// the better of the two applies, and the chest discount is consumed only
  /// when it was the one used. False when the balance is short.
  Future<bool> buyAtOffer(ShopItem item, int offerPct) async {
    await load();
    if (owned.contains(item.id)) return true;
    final pct = offerPct > discountPct ? offerPct : discountPct;
    final price = (item.price * (100 - pct)) ~/ 100;
    if (!await GameCoins.shared.spend(price)) return false;
    owned.add(item.id);
    if (item.kind == ShopKind.accessory) _wear(item.id);
    if (discountPct > 0 && discountPct >= offerPct) discountPct = 0;
    notifyListeners();
    await _save();
    return true;
  }

  /// Open a mystery chest: spends [tier.price] and applies the rolled reward.
  /// Null when the balance is short. Chests never take the discount.
  Future<ChestReward?> buyChest(
    ChestTier tier,
    GamePoints points, {
    Random? random,
  }) async {
    await load();
    if (!await GameCoins.shared.spend(tier.price)) return null;
    final r = random ?? Random();
    final unowned = kShopCatalog
        .where((i) => i.kind == ShopKind.accessory && !owned.contains(i.id))
        .toList();
    final reward = rollChest(
      tier,
      unowned,
      r.nextDouble(),
      r.nextDouble(),
      r.nextDouble(),
    );
    switch (reward.kind) {
      case ChestRewardKind.outfit:
        owned.add(reward.item!.id);
        _wear(reward.item!.id);
      case ChestRewardKind.points:
        await GameCoins.shared.grant(reward.points);
      case ChestRewardKind.discount:
        if (reward.discountPct > discountPct) discountPct = reward.discountPct;
    }
    notifyListeners();
    await _save();
    return reward;
  }

  /// Applies a chest prize WITHOUT charging (golden-match / treasure-island
  /// drops). The prize is rolled and saved here, so it survives an app close
  /// before the opening animation plays: award first, animate second.
  Future<ChestReward> grantChest(ChestTier tier, {Random? random}) async {
    await load();
    final r = random ?? Random();
    final unowned = kShopCatalog
        .where((i) => i.kind == ShopKind.accessory && !owned.contains(i.id))
        .toList();
    final reward = rollChest(
      tier,
      unowned,
      r.nextDouble(),
      r.nextDouble(),
      r.nextDouble(),
    );
    switch (reward.kind) {
      case ChestRewardKind.outfit:
        owned.add(reward.item!.id);
        _wear(reward.item!.id);
      case ChestRewardKind.points:
        await GameCoins.shared.grant(reward.points);
      case ChestRewardKind.discount:
        if (reward.discountPct > discountPct) discountPct = reward.discountPct;
    }
    notifyListeners();
    await _save();
    return reward;
  }

  Future<void> toggleWorn(String id) async {
    await load();
    if (!owned.contains(id)) return;
    if (!worn.remove(id)) _wear(id);
    notifyListeners();
    await _save();
  }
}
