import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/treasure_page.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/games/treasure_logic.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day1 = DateTime(2026, 12, 7, 10);
  final day2 = DateTime(2026, 12, 8, 0, 1);

  test(
    'map: same day same map, 1 chest, exact tile counts, new day differs',
    () {
      final a = generateTreasureMap(day1, salt: 777);
      final b = generateTreasureMap(DateTime(2026, 12, 7, 23, 59), salt: 777);
      expect(a, b);
      expect(a.length, 36);
      int n(TreasureTile t) => a.where((x) => x == t).length;
      expect(n(TreasureTile.chest), 1);
      expect(n(TreasureTile.gem), TreasureConfig.gems);
      expect(n(TreasureTile.pouch), TreasureConfig.pouches);
      expect(n(TreasureTile.crab), TreasureConfig.crabs);
      expect(generateTreasureMap(day2, salt: 777), isNot(a));
      expect(
        generateTreasureMap(day1, salt: 778),
        isNot(a),
        reason: 'per install',
      );
    },
  );

  test(
    '3 digs a day, payouts in range, persisted, reset at midnight',
    () async {
      SharedPreferences.setMockInitialValues({'treasure_install_id_v1': 777});
      var s = await TreasureState.load(day1);
      expect(s.digsLeft, 3);
      final r = Random(1);
      var paid = 0;
      for (var i = 0; i < 36 && !s.exhausted; i++) {
        final d = await s.dig(i, random: r);
        expect(d, isNotNull);
        if (d!.tile == TreasureTile.pouch) {
          expect(d.coins, inInclusiveRange(5, 15));
        } else if (d.tile == TreasureTile.gem) {
          expect(d.coins, inInclusiveRange(20, 30));
        } else {
          expect(d.coins, 0);
        }
        paid += d.net;
      }
      expect(s.exhausted, isTrue);
      expect(await s.dig(35), isNull, reason: 'no 4th dig');
      expect(s.haul, paid < 0 ? 0 : paid);
      // survives a restart the same day
      final again = await TreasureState.load(day1);
      expect(again.digsLeft, 0);
      expect(again.dug.map((d) => d.index), s.dug.map((d) => d.index));
      expect(again.haul, s.haul);
      expect(again.bestHaul, s.haul);
      // midnight: fresh map, digs and haul; best haul kept
      final next = await TreasureState.load(day2);
      expect(next.digsLeft, 3);
      expect(next.haul, 0);
      expect(next.bestHaul, s.haul);
      expect(again.isStale(day2), isTrue);
    },
  );

  test('crab steals up to 5 but never more than the haul', () async {
    SharedPreferences.setMockInitialValues({'treasure_install_id_v1': 777});
    final s = await TreasureState.load(day1);
    final crab = s.map.indexOf(TreasureTile.crab);
    final first = await s.dig(crab);
    expect(first!.stolen, 0);
    expect(first.net, 0);
    expect(await s.dig(crab), isNull, reason: 'tile already open');
  });

  testWidgets('page: dig awards coins first, exhausted shows ارجع بكرة', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'treasure_install_id_v1': 777});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.light]),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TreasurePage(
            random: Random(2),
            clock: () => day1,
            showChestAnimation: false,
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('tr_digs')), findsOneWidget);
    final map = generateTreasureMap(day1, salt: 777);
    // dig a pouch and a sand tile, then the chest
    final pouch = map.indexOf(TreasureTile.pouch);
    await t.tap(find.byKey(Key('tr_tile_$pouch')));
    await t.pump(const Duration(milliseconds: 400));
    expect(GameCoins.shared.earned, inInclusiveRange(5, 15));
    expect(find.text('الحفر المتبقي: 2'), findsOneWidget);
    final sand = map.indexOf(TreasureTile.sand);
    await t.tap(find.byKey(Key('tr_tile_$sand')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('الحفر المتبقي: 1'), findsOneWidget);
    final sand2 = map.lastIndexOf(TreasureTile.sand);
    await t.tap(find.byKey(Key('tr_tile_$sand2')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('tr_exhausted')), findsOneWidget);
    expect(find.text('ارجع بكرة'), findsOneWidget);
  });

  testWidgets('page: chest tile grants a box before any animation', (t) async {
    SharedPreferences.setMockInitialValues({'treasure_install_id_v1': 777});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.light]),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TreasurePage(
            random: Random(4),
            clock: () => day1,
            showChestAnimation: false,
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    final chest = generateTreasureMap(
      day1,
      salt: 777,
    ).indexOf(TreasureTile.chest);
    await t.tap(find.byKey(Key('tr_tile_$chest')));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('وجدت صندوق كنز!'), findsOneWidget);
    final s = await TreasureState.load(day1);
    expect(s.chestsFound, 1, reason: 'saved before animating');
  });

  test(
    'crash between save and payout: the dig is flagged and recoverable',
    () async {
      SharedPreferences.setMockInitialValues({'treasure_install_id_v1': 777});
      var s = await TreasureState.load(day1);
      final pouch = s.map.indexOf(TreasureTile.pouch);
      final d = await s.dig(pouch, random: Random(1));
      expect(d!.granted, isFalse);
      // "kill the app" and reload
      s = await TreasureState.load(day1);
      expect(s.ungranted.length, 1);
      await s.markGranted(s.ungranted.first);
      s = await TreasureState.load(day1);
      expect(s.ungranted, isEmpty);
      expect(s.digsLeft, 2, reason: 'the dig stays spent');
    },
  );

  test('install salt is stable per install', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await TreasureState.installSalt();
    expect(await TreasureState.installSalt(), a);
  });
}
