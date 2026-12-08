import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
  });

  test('grant, spend and persist', () async {
    final c = GameCoins.shared;
    await c.load();
    await c.grant(300);
    expect(await c.spend(100), isTrue);
    expect(c.earned, 300);
    expect(c.spent, 100);
    expect(c.balance, 200);
    expect(await c.spend(201), isFalse);
    c.debugReset();
    await c.load();
    expect(c.balance, 200);
  });

  test('spent never exceeds earned, merged values never decrease', () async {
    final c = GameCoins.shared;
    await c.load();
    await c.grant(100);
    await c.adoptMerged({'earned': 500, 'spent': 900});
    expect(c.earned, 500);
    expect(c.spent, 500);
    await c.adoptMerged({'earned': 10, 'spent': 0});
    expect(c.earned, 500);
    expect(c.spent, 500);
  });

  test('rarity tiers and Cherry Phoenix price', () {
    expect(rarityForPrice(300), ItemRarity.common);
    expect(rarityForPrice(500), ItemRarity.rare);
    expect(rarityForPrice(900), ItemRarity.rare);
    expect(rarityForPrice(kCherryPhoenixCoins), ItemRarity.epic);
    expect(rarityForPrice(1800), ItemRarity.epic);
    expect(rarityForPrice(2500), ItemRarity.legendary);
    expect(rarityLabelAr(ItemRarity.epic), 'ملحمي');
    expect(kCherryPhoenixCoins, 1000);
  });
}
