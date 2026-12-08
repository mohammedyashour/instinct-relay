import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rarity tier of a shop or wardrobe item.
enum ItemRarity { common, rare, epic, legendary }

/// Rarity from a coin price: under 500 common, 500-999 rare, 1000-1999 epic,
/// 2000+ legendary (four tiers, per the final shop design).
ItemRarity rarityForPrice(int price) => price >= 2000
    ? ItemRarity.legendary
    : price >= 1000
    ? ItemRarity.epic
    : price >= 500
    ? ItemRarity.rare
    : ItemRarity.common;

String rarityLabelAr(ItemRarity r) => switch (r) {
  ItemRarity.common => 'عادي',
  ItemRarity.rare => 'نادر',
  ItemRarity.epic => 'ملحمي',
  ItemRarity.legendary => 'أسطوري',
};

/// Cherry Phoenix unlock price in coins.
const kCherryPhoenixCoins = 1000;

/// Coins: earned from games, spent in the shop. Local and persistent, same
/// pattern as [GamePoints]. Points now come only from walking and habits.
class GameCoins extends ChangeNotifier {
  static final GameCoins shared = GameCoins();

  static const _kEarned = 'game_coins_earned_v1';
  static const _kSpent = 'game_coins_spent_v1';

  int earned = 0;
  int spent = 0;
  bool _loaded = false;

  /// Cloud-sync hook, wired by WalletSyncBridge.
  void Function()? onWalletChanged;

  int get balance => earned - spent;

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    earned = p.getInt(_kEarned) ?? 0;
    spent = p.getInt(_kSpent) ?? 0;
    if (spent > earned) spent = earned;
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kEarned, earned);
    await p.setInt(_kSpent, spent);
  }

  /// Credit [coins] (game rewards, chest refunds).
  Future<void> grant(int coins) async {
    if (coins <= 0) return;
    await load();
    earned += coins;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
  }

  /// Spend [coins]. False when the balance is short. Spent never exceeds earned.
  Future<bool> spend(int coins) async {
    await load();
    if (coins < 0 || balance < coins) return false;
    spent += coins;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
    return true;
  }

  /// Applies the server's merged coins ({earned, spent}). Values only grow
  /// locally; spent is clamped to earned.
  Future<void> adoptMerged(Map<String, int> merged) async {
    await load();
    var e = merged['earned'] ?? earned;
    var s = merged['spent'] ?? spent;
    if (e < earned) e = earned;
    if (s < spent) s = spent;
    if (s > e) s = e;
    if (e == earned && s == spent) return;
    earned = e;
    spent = s;
    notifyListeners();
    await _save();
  }

  @visibleForTesting
  void debugReset() {
    earned = 0;
    spent = 0;
    _loaded = false;
  }
}
