import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('points award, persist and reload', () async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    final p = GamePoints();
    await p.load();
    expect(p.total, 0);
    await p.award(10, 'xo:easy');
    await p.award(30, 'bingo:1');
    // Game wins pay COINS; points stay untouched.
    expect(p.total, 0);
    expect(GameCoins.shared.balance, 40);
    expect(p.winsOf('xo:easy'), 1);

    // a fresh instance sees the saved balance
    final p2 = GamePoints();
    await p2.load();
    expect(p2.total, 0);
    GameCoins.shared.debugReset();
    await GameCoins.shared.load();
    expect(GameCoins.shared.balance, 40);
    expect(p2.winsOf('bingo:1'), 1);
    expect(p2.winsOf('xo:hard'), 0);
  });

  test('point tables match the announced values', () {
    expect(kXoWinPoints['easy'], 10);
    expect(kXoWinPoints['medium'], 25);
    expect(kXoWinPoints['hard'], 50);
    expect(kXoDrawPoints, 5);
    expect(kBingoWinPoints(1), 30);
    expect(kBingoWinPoints(2), 50);
    expect(kBingoWinPoints(3), 75);
  });
}
