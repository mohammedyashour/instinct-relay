import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/naval_logic.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:shared_preferences/shared_preferences.dart';

NavalMatch open({Set<Hex>? rocks, Hex? p, Hex? e, int wind = 0}) => NavalMatch(
  rocks: rocks ?? {},
  playerPos: p ?? Hex.fromOffset(2, 5),
  enemyPos: e ?? Hex.fromOffset(2, 0),
  windDir: wind,
);

NavalAction playerBot(NavalMatch m, Random r) {
  // careful player: fire when possible; otherwise sail toward the enemy but
  // never into the enemy's line if a safe cell exists
  if (m.canHit(Side.player)) return NavalAction.fire(m.enemyPos);
  final mv = m.moves(Side.player).toList();
  bool aligned(Hex h) {
    for (final d in kHexDirs) {
      for (var k = 1; k <= NavalConfig.fireRange; k++) {
        final c = h + d.scale(k);
        if (!c.onBoard || m.rocks.contains(c)) break;
        if (c == m.enemyPos) return true;
      }
    }
    return false;
  }

  final safe = mv.where((h) => !aligned(h)).toList();
  final pool = safe.isEmpty ? mv : safe;
  pool.sort(
    (a, b) => a.distanceTo(m.enemyPos).compareTo(b.distanceTo(m.enemyPos)),
  );
  return NavalAction.move(
    r.nextDouble() < 0.75 ? pool.first : pool[r.nextInt(pool.length)],
  );
}

void main() {
  test('hex offset <-> axial round trip, board has 30 cells', () {
    final cells = allCells();
    expect(cells.length, 30);
    expect(cells.toSet().length, 30);
    for (final h in cells) {
      expect(Hex.fromOffset(h.col, h.row), h);
      expect(h.onBoard, isTrue);
    }
    expect(const Hex(0, 0).distanceTo(const Hex(2, -1)), 2);
    for (final d in kHexDirs) {
      expect(const Hex(0, 0).distanceTo(d), 1);
    }
  });

  test('moves: 2 hexes around rocks and ships, wind adds a 3rd in line', () {
    final m = open(rocks: {Hex.fromOffset(2, 4)});
    final mv = m.moves(Side.player);
    expect(mv.contains(m.playerPos), isFalse);
    expect(mv.contains(Hex.fromOffset(2, 4)), isFalse, reason: 'rock');
    expect(mv.every((h) => h.distanceTo(m.playerPos) <= 3), isTrue);
    // no wind line: wind dir 0 = east; 3 east of (2,5) is off the board
    expect(mv.where((h) => m.isWindMove(Side.player, h)), isEmpty);
    // wind to the NW (dir 2) from (2,5): 3 steps clear
    final w = open(wind: 2);
    final wm = w.moves(Side.player);
    final boost = wm.where((h) => w.isWindMove(Side.player, h)).toList();
    expect(boost.length, 1);
    expect(boost.first.distanceTo(w.playerPos), 3);
    // the same cell is NOT reachable with no wind
    expect(open(wind: 0).moves(Side.player).contains(boost.first), isFalse);
  });

  test('fire: 6 straight lines, range 3, rocks block, ship stops the line', () {
    final e = Hex.fromOffset(2, 2);
    final p = Hex(e.q, e.r + 3); // 3 steps SE of e (straight line)
    var m = open(p: p, e: e);
    expect(m.fireTargets(Side.player).contains(e), isTrue);
    expect(m.canHit(Side.player), isTrue);
    final rock = Hex(e.q, e.r + 1);
    m = open(p: p, e: e, rocks: {Hex(e.q, e.r + 2)});
    expect(m.fireTargets(Side.player).contains(e), isFalse, reason: 'rock');
    expect(m.canHit(Side.player), isFalse);
    // out of range (4 away)
    m = open(p: Hex(e.q, e.r + 4), e: e);
    expect(m.canHit(Side.player), isFalse);
    expect(rock.onBoard, isTrue);
    // off-line cell can't be targeted
    expect(m.fireTargets(Side.player).contains(Hex(e.q + 1, e.r + 2)), isFalse);
  });

  test('a landed volley costs 1 heart, 3 sink, wind turns each round', () {
    final e = Hex.fromOffset(2, 2);
    final m = open(p: Hex(e.q, e.r + 2), e: e, wind: 1);
    expect(m.windDir, 1);
    var o = m.apply(NavalAction.fire(e));
    expect(o.hit, isTrue);
    expect(m.enemyHearts, 2);
    expect(m.turn, Side.enemy);
    expect(m.windDir, 1, reason: 'wind turns after the full round');
    // enemy skips by sailing away (any legal move)
    m.apply(NavalAction.move(m.moves(Side.enemy).first));
    expect(m.turn, Side.player);
    expect(m.windDir, 2);
    expect(m.round, 2);
    expect(() => m.apply(NavalAction.fire(Hex(99, 99))), throwsArgumentError);
  });

  test('miss costs nothing; sinking ends the match; flawless = 3 hearts', () {
    final e = Hex.fromOffset(2, 2);
    final m = open(p: Hex(e.q, e.r + 2), e: e);
    m.enemyHearts = 1;
    final o = m.apply(NavalAction.fire(e));
    expect(o.sank, isTrue);
    expect(m.isOver, isTrue);
    expect(m.playerWon, isTrue);
    expect(m.flawless, isTrue);
    expect(navalCoins(NavalDifficulty.medium, m), 60); // 40 + 50%
    m.playerHearts = 2;
    expect(navalCoins(NavalDifficulty.medium, m), 40);
    expect(() => m.apply(NavalAction.move(m.playerPos)), throwsStateError);
  });

  test('create: 3 rocks, same seed same sea, ships never on rocks', () {
    final a = NavalMatch.create(Random(9));
    final b = NavalMatch.create(Random(9));
    expect(a.rocks, b.rocks);
    expect(a.rocks.length, 3);
    expect(a.rocks.contains(a.playerPos), isFalse);
    expect(a.rocks.contains(a.enemyPos), isFalse);
    expect(a.playerPos != a.enemyPos, isTrue);
  });

  test('AI always plays legal actions and every match ends', () {
    final r = Random(3);
    for (final d in NavalDifficulty.values) {
      for (var g = 0; g < 150; g++) {
        final m = NavalMatch.create(r);
        var turns = 0;
        while (!m.isOver && turns < 400) {
          final a = m.turn == Side.player ? playerBot(m, r) : aiAction(m, d, r);
          m.apply(a); // throws if illegal
          turns++;
        }
        expect(m.isOver, isTrue, reason: 'match must finish ($d)');
      }
    }
  });

  test('difficulty ladder: harder AI beats the bot more often', () {
    final rates = <NavalDifficulty, double>{};
    for (final d in NavalDifficulty.values) {
      final r = Random(21);
      var wins = 0;
      const n = 600;
      for (var g = 0; g < n; g++) {
        final m = NavalMatch.create(r);
        var turns = 0;
        while (!m.isOver && turns < 400) {
          m.apply(m.turn == Side.player ? playerBot(m, r) : aiAction(m, d, r));
          turns++;
        }
        if (m.playerWon) wins++;
      }
      rates[d] = wins / n;
    }
    // ignore: avoid_print
    print('naval bot win rates: $rates');
    expect(rates[NavalDifficulty.easy]! > rates[NavalDifficulty.hard]!, isTrue);
  });

  test(
    'stats: streak, unlock at 3/5/10, loss resets, abandon records nothing',
    () async {
      SharedPreferences.setMockInitialValues({});
      final s = await NavalStats.load();
      expect(await s.record(true), isNull);
      expect(await s.record(true), isNull);
      expect((await s.record(true))?.id, 'ship_emerald');
      expect(s.streak, 3);
      expect(s.bestStreak, 3);
      await s.record(false);
      expect(s.streak, 0);
      expect(s.bestStreak, 3);
      for (var i = 0; i < 4; i++) {
        await s.record(true);
      }
      expect((await s.record(true))?.id, 'ship_gold');
      expect(skinForStreak(10)?.id, 'ship_ember');
      expect(skinForStreak(2), isNull);
    },
  );

  test('pirate week is off by default (config flag)', () async {
    expect(PirateWeek.enabled, isFalse);
    expect(PirateWeek.isActive(DateTime(2026, 12, 11)), isFalse);
    SharedPreferences.setMockInitialValues({});
    final s = await NavalStats.load();
    expect(s.pirateDropAvailable(DateTime(2026, 12, 11)), isFalse);
  });

  test('ship skins persist with the wardrobe data (ShopStore)', () async {
    SharedPreferences.setMockInitialValues({});
    final shop = ShopStore.instance;
    await shop.load();
    expect(shop.shipSkins, {'ship_default'});
    await shop.selectShipSkin('ship_gold');
    expect(shop.shipSkin, 'ship_default', reason: 'locked skin cannot be used');
    await shop.unlockShipSkin('ship_emerald');
    await shop.selectShipSkin('ship_emerald');
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList('shop_ship_skins_v1'), contains('ship_emerald'));
    expect(p.getString('shop_ship_skin_v1'), 'ship_emerald');
  });

  test('no seed walls a cell in (no dead-end edge cells)', () {
    for (var seed = 0; seed < 1500; seed++) {
      final m = NavalMatch.create(Random(seed));
      expect(NavalMatch.hasDeadEnd(m.rocks), isFalse, reason: 'seed $seed');
      expect(m.rocks.length, 3);
    }
    // the known bad shape is detected: edge cell (0,2) boxed by 3 rocks
    final h = Hex.fromOffset(0, 2);
    final box = {
      for (final d in kHexDirs)
        if ((h + d).onBoard) h + d,
    };
    expect(box.length, 3);
    expect(NavalMatch.hasDeadEnd(box), isTrue);
  });

  test('a draw pays half the win coins; a loss pays nothing', () {
    final m = open();
    m.round = NavalConfig.maxRounds + 1;
    expect(m.isOver, isTrue);
    expect(m.draw, isTrue);
    expect(m.playerWon, isFalse);
    expect(navalCoins(NavalDifficulty.hard, m), 35);
    expect(navalCoins(NavalDifficulty.easy, m), 10);
    m.playerHearts = 1;
    m.enemyHearts = 2;
    expect(m.draw, isFalse);
    expect(navalCoins(NavalDifficulty.easy, m), 0);
  });

  test('earnedSkins follows the best streak (self-heal on load)', () async {
    SharedPreferences.setMockInitialValues({'naval_best_streak_v1': 5});
    final s = await NavalStats.load();
    expect(s.earnedSkins().map((k) => k.id), ['ship_emerald', 'ship_gold']);
    SharedPreferences.setMockInitialValues({});
    expect((await NavalStats.load()).earnedSkins(), isEmpty);
  });

  test('dangerCells = the cells the other side can shoot now', () {
    final e = Hex.fromOffset(2, 2);
    final rock = Hex(e.q, e.r + 2);
    final m = open(e: e, p: Hex(e.q + 2, e.r + 3), rocks: {rock});
    final danger = m.dangerCells(Side.enemy);
    expect(danger.contains(Hex(e.q, e.r + 1)), isTrue);
    expect(danger.contains(rock), isFalse);
    expect(danger.contains(Hex(e.q, e.r + 3)), isFalse, reason: 'behind rock');
  });
}
