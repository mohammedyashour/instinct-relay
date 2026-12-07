import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('adoptRemotePoints grants each remote point exactly once', () async {
    SharedPreferences.setMockInitialValues({});
    final w = GamePoints();
    await w.load();
    expect(w.total, 0);
    expect(w.lifetime, 0);

    await w.adoptRemotePoints(40); // habits + prayer report 40 points
    expect(w.total, 40);
    expect(w.lifetime, 40);

    // Repeated dashboard refreshes with the same value grant nothing.
    await w.adoptRemotePoints(40);
    await w.adoptRemotePoints(40);
    expect(w.total, 40);

    // A lower later value never subtracts.
    await w.adoptRemotePoints(25);
    expect(w.total, 40);

    // New remote points grant only the delta.
    await w.adoptRemotePoints(55);
    expect(w.total, 55);
    expect(w.lifetime, 55);
  });

  test('high-water mark survives a reload (no double granting)', () async {
    SharedPreferences.setMockInitialValues({});
    final w = GamePoints();
    await w.load();
    await w.adoptRemotePoints(30);
    final coinsBefore = GameCoins.shared.earned;
    await w.award(10, 'xo:easy'); // game win pays COINS, not points
    expect(w.total, 30, reason: 'points come only from walking and habits');
    expect(GameCoins.shared.earned, coinsBefore + 10);
    expect(w.wins['xo:easy'], 1);

    // Simulate an app restart: same prefs, fresh instances.
    final w2 = GamePoints();
    await w2.load();
    expect(w2.total, 30);
    expect(w2.lifetime, 30);
    expect(w2.wins['xo:easy'], 1);
    final c2 = GameCoins();
    await c2.load();
    expect(c2.earned, coinsBefore + 10);
    await w2.adoptRemotePoints(30); // dashboard still says 30
    expect(w2.total, 30, reason: 'remote points must not be granted twice');
  });

  test('spending never lowers lifetime (level basis)', () async {
    SharedPreferences.setMockInitialValues({});
    final w = GamePoints();
    await w.load();
    await w.grant(100);
    expect(w.lifetime, 100);
    expect(await w.spend(60), isTrue);
    expect(w.total, 40);
    expect(w.lifetime, 100);
  });

  test('migration: legacy installs without lifetime adopt their balance',
      () async {
    SharedPreferences.setMockInitialValues({'games_points_total_v1': 114});
    final w = GamePoints();
    await w.load();
    expect(w.total, 114);
    expect(w.lifetime, 114, reason: 'existing balance becomes lifetime');
  });

  test('adoptMerged adopts the authoritative server snapshot (total can drop after a spend elsewhere)', () async {
    SharedPreferences.setMockInitialValues({});
    final w = GamePoints();
    await w.load();
    await w.grant(50);
    await w.adoptMerged({'total': 80, 'lifetime': 90});
    expect(w.total, 80);
    expect(w.lifetime, 90);
    await w.adoptMerged({'total': 20, 'lifetime': 90});
    expect(w.total, 20);
    expect(w.lifetime, 90);
  });
}
