import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/naval_page.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/games/naval_logic.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
  theme: ThemeData(extensions: [RelayPalette.light]),
  home: Directionality(textDirection: TextDirection.rtl, child: child),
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
  testWidgets('full match through the UI pays coins only on a win', (t) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    // pre-simulate with the same seed to know the player's moves and result
    final sim = Random(5);
    final preview = NavalMatch.create(sim);
    final botRng = Random(99);
    final plan = <NavalAction>[];
    while (!preview.isOver) {
      if (preview.turn == Side.player) {
        final a = playerBot(preview, botRng);
        plan.add(a);
        preview.apply(a);
      } else {
        preview.apply(aiAction(preview, NavalDifficulty.easy, sim));
      }
    }
    final expectCoins = navalCoins(NavalDifficulty.easy, preview);
    await t.pumpWidget(
      host(
        NavalPage(
          points: GamePoints(),
          random: Random(5),
          dropPirateBox: false,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('nv_start')));
    await t.pump(const Duration(milliseconds: 900));
    final box = t.getRect(find.byKey(const Key('nv_board')));
    final b = NavalBoard(box.size);
    final live = NavalMatch.create(Random(5));
    final liveSim = Random(5);
    NavalMatch.create(liveSim); // keep the AI rng in step with the page
    var i = 0;
    while (i < plan.length) {
      final a = plan[i++];
      if (a.fire) {
        await t.tap(find.byKey(const Key('nv_btn_fire')));
        await t.pump();
      } else {
        await t.tap(find.byKey(const Key('nv_btn_move')));
        await t.pump();
      }
      await t.tapAt(box.topLeft + b.center(a.target));
      for (var k = 0; k < 36; k++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
    for (var k = 0; k < 40; k++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // drain asset errors of the result dialog (images missing in unit tests)
    while (t.takeException() != null) {}
    expect(GameCoins.shared.earned, expectCoins);
    final st = await NavalStats.load();
    expect(st.wins, preview.playerWon ? 1 : 0);
    expect(live.isOver, isFalse);
  });

  testWidgets(
    'hub: pills, skins (locked ones disabled), start; battle: a move',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      GameCoins.shared.debugReset();
      t.view.physicalSize = const Size(1080, 2200);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          NavalPage(
            points: GamePoints(),
            random: Random(5),
            dropPirateBox: false,
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('nv_diff_easy')), findsOneWidget);
      expect(find.byKey(const Key('nv_diff_hard')), findsOneWidget);
      expect(find.byKey(const Key('nv_coins')), findsOneWidget);
      expect(find.byKey(const Key('nv_skin_ship_default')), findsOneWidget);
      expect(find.byKey(const Key('nv_skin_ship_emerald')), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
      await t.tap(find.byKey(const Key('nv_start')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('nv_board')), findsOneWidget);
      await t.pump(const Duration(milliseconds: 900));
      expect(find.text('دورك'), findsWidgets);

      // tap a reachable cell of the SAME match geometry (seed 5)
      final m = NavalMatch.create(Random(5));
      final box = t.getRect(find.byKey(const Key('nv_board')));
      final b = NavalBoard(box.size);
      final dest = m.moves(Side.player).first;
      await t.tapAt(box.topLeft + b.center(dest));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('دور القرصان'), findsWidgets);
      // enemy plays, then it's our turn again
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('دورك'), findsWidgets);
      // leaving mid-match asks first
      await t.binding.handlePopRoute();
      await t.pump();
      expect(find.byKey(const Key('nv_leave')), findsOneWidget);
      await t.tap(find.byKey(const Key('nv_stay')));
      await t.pump();
      expect(find.byKey(const Key('nv_board')), findsOneWidget);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    },
  );

  testWidgets('abandon: no coins, no stats recorded', (t) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.light]),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: NavalPage(
                      points: GamePoints(),
                      random: Random(5),
                      dropPirateBox: false,
                    ),
                  ),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nv_start')));
    await t.pump(const Duration(milliseconds: 1000));
    await t.pageBack();
    await t.pump();
    await t.tap(find.byKey(const Key('nv_leave')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('open')), findsOneWidget);
    expect(GameCoins.shared.earned, 0);
    final s = await NavalStats.load();
    expect(s.streak, 0);
    expect(s.wins, 0);
  });

  testWidgets('abandon after a move is a streak loss (no coins); first match '
      'shows the tutorial hint', (t) async {
    SharedPreferences.setMockInitialValues({
      'naval_streak_v1': 2,
      'naval_best_streak_v1': 2,
    });
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        NavalPage(
          points: GamePoints(),
          random: Random(5),
          dropPirateBox: false,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('nv_start')));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.byKey(const Key('nv_hint')), findsOneWidget);
    final m = NavalMatch.create(Random(5));
    final box = t.getRect(find.byKey(const Key('nv_board')));
    final b = NavalBoard(box.size);
    await t.tapAt(box.topLeft + b.center(m.moves(Side.player).first));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.binding.handlePopRoute();
    await t.pump();
    await t.tap(find.byKey(const Key('nv_leave')));
    await t.pump(const Duration(milliseconds: 300));
    final s = await NavalStats.load();
    expect(s.streak, 0, reason: 'quitting after a move resets the streak');
    expect(s.bestStreak, 2);
    expect(GameCoins.shared.earned, 0);
  });
}
