import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/penalty_page.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/games/penalty_logic.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

PenaltyMatch play(String player, String ai) {
  final m = PenaltyMatch();
  var pi = 0, ai_ = 0;
  while (!m.isOver && (pi < player.length || ai_ < ai.length)) {
    if (m.nextRole == PenaltyRole.player) {
      m.record(PenaltyRole.player, player[pi++] == '1');
    } else {
      m.record(PenaltyRole.keeper, ai[ai_++] == '1');
    }
  }
  return m;
}

void main() {
  test('zones map to a 3x2 goal', () {
    expect(zoneOf(0, 0), 0);
    expect(zoneOf(2, 1), 5);
    expect(zoneCol(4), 1);
    expect(zoneRow(4), 1);
  });

  test('keeper save chance: 40/60/75, each level capped at itself', () {
    expect(keeperSaveChance(PenaltyDifficulty.easy), closeTo(0.40, 1e-9));
    expect(keeperSaveChance(PenaltyDifficulty.medium), closeTo(0.60, 1e-9));
    expect(keeperSaveChance(PenaltyDifficulty.hard), closeTo(0.75, 1e-9));
    for (final d in PenaltyDifficulty.values) {
      for (final w in [0.0, 0.3, 0.5, 0.8, 1.0]) {
        expect(
          keeperSaveChance(d, winRate: w) <=
              PenaltyConfig.keeperSaveChance[d]! + 1e-9,
          isTrue,
          reason: 'never above its own level',
        );
      }
    }
    expect(
      keeperSaveChance(PenaltyDifficulty.medium, winRate: 1.0),
      closeTo(0.60, 1e-9),
    );
    expect(
      keeperSaveChance(PenaltyDifficulty.medium, winRate: 0.0),
      closeTo(0.50, 1e-9),
      reason: 'a struggling player gets a weaker keeper',
    );
  });

  test('telegraph points at the real column at the stated rate', () {
    final r = Random(11);
    for (final d in PenaltyDifficulty.values) {
      var right = 0;
      const n = 4000;
      for (var i = 0; i < n; i++) {
        final s = aiShot(d, const [], r);
        if (s.tellCol == zoneCol(s.zone)) right++;
      }
      expect(
        right / n,
        closeTo(PenaltyConfig.telegraphReliability[d]!, 0.04),
      );
    }
  });

  test('simulated match win rates (player reads the telegraph)', () {
    final out = <PenaltyDifficulty, double>{};
    for (final d in PenaltyDifficulty.values) {
      final r = Random(5);
      var wins = 0;
      const n = 3000;
      for (var g = 0; g < n; g++) {
        final m = PenaltyMatch();
        while (!m.isOver) {
          if (m.nextRole == PenaltyRole.player) {
            // average player: random zone
            final shot = Shot(
              zone: r.nextInt(6),
              power: 0.6 + r.nextDouble() * 0.2,
            );
            final dive = keeperDive(shot, d, 0.5, r.nextDouble(), r.nextDouble());
            m.record(
              PenaltyRole.player,
              resolveShot(shot, dive, r.nextDouble()) == ShotResult.goal,
            );
          } else {
            final shot = aiShot(d, const [], r);
            // player dives to the telegraphed column, random row
            final dive = zoneOf(shot.tellCol!, r.nextInt(2));
            m.record(
              PenaltyRole.keeper,
              resolveShot(shot, dive, r.nextDouble()) == ShotResult.goal,
            );
          }
        }
        if (m.playerWon) wins++;
      }
      out[d] = wins / n;
    }
    // ignore: avoid_print
    print('sim win rates: $out');
    expect(out[PenaltyDifficulty.easy]!, greaterThan(0.48));
    expect(
      out[PenaltyDifficulty.easy]! > out[PenaltyDifficulty.medium]! &&
          out[PenaltyDifficulty.medium]! > out[PenaltyDifficulty.hard]!,
      isTrue,
    );
  });

  test('flickPower: natural flick is never over the bar', () {
    expect(flickPower(10, 800), 0.0);
    expect(flickPower(800 * 0.4, 800), closeTo(0.45, 1e-9));
    expect(flickPower(800 * 0.6, 800), closeTo(PenaltyConfig.maxPower, 1e-9));
    expect(flickPower(5000, 800), PenaltyConfig.maxPower);
    expect(PenaltyConfig.maxPower < PenaltyConfig.overBarPower, isTrue);
    const hardest = Shot(zone: 1, power: PenaltyConfig.maxPower);
    expect(resolveShot(hardest, null, 0.0), ShotResult.goal);
  });

  test('keeper dive reads the shot at the stated rate', () {
    final r = Random(7);
    var saves = 0;
    const n = 4000;
    for (var i = 0; i < n; i++) {
      const s = Shot(zone: 2, power: 0.7);
      final d = keeperDive(
        s,
        PenaltyDifficulty.medium,
        0.5,
        r.nextDouble(),
        r.nextDouble(),
      );
      if (d == s.zone) saves++;
    }
    expect(saves / n, closeTo(0.60, 0.04));
  });

  test('resolveShot: goal, save, post, over the bar', () {
    const low = Shot(zone: 3, power: 0.5);
    expect(resolveShot(low, 3, 0.9), ShotResult.save);
    expect(resolveShot(low, 4, 0.9), ShotResult.goal);
    expect(resolveShot(low, null, 0.9), ShotResult.goal);
    const hotCorner = Shot(zone: 0, power: 0.9);
    expect(resolveShot(hotCorner, 5, 0.1), ShotResult.post);
    expect(resolveShot(hotCorner, 5, 0.9), ShotResult.goal);
    const wild = Shot(zone: 1, power: 1.0);
    expect(resolveShot(wild, null, 0.0), ShotResult.miss);
  });

  test('best of 5: all 5 rounds are played even when one side leads', () {
    final m = play('111111', '000000');
    expect(m.playerKicks.length, 5);
    expect(m.aiKicks.length, 5);
    expect(m.isOver, isTrue);
    expect(m.playerWon, isTrue);
  });

  test('best of 5: regulation result and perfect 5/5', () {
    final m = play('11111', '10100');
    expect(m.isOver, isTrue);
    expect(m.playerWon, isTrue);
    expect(m.perfect, isTrue);
    expect(penaltyCoins(PenaltyDifficulty.hard, m), 50 * 2);
    final w = play('11101', '10100');
    expect(w.playerWon, isTrue);
    expect(w.perfect, isFalse);
    expect(penaltyCoins(PenaltyDifficulty.easy, w), 15);
  });

  test('tie after 5 goes to sudden death', () {
    final m = play('11000', '11000');
    expect(m.isOver, isFalse);
    expect(m.suddenDeath, isTrue);
    m.record(PenaltyRole.player, true);
    expect(m.isOver, isFalse, reason: 'ai still has to kick');
    m.record(PenaltyRole.keeper, false);
    expect(m.isOver, isTrue);
    expect(m.playerWon, isTrue);
    expect(m.perfect, isFalse);
  });

  test('loss pays nothing', () {
    final m = play('00000', '11100');
    expect(m.isOver, isTrue);
    expect(m.playerWon, isFalse);
    expect(penaltyCoins(PenaltyDifficulty.hard, m), 0);
  });

  test('suggestion follows the recent win rate', () {
    expect(suggestDifficulty([]), PenaltyDifficulty.easy);
    expect(suggestDifficulty([true, true]), PenaltyDifficulty.easy);
    expect(
      suggestDifficulty([true, true, true, false]),
      PenaltyDifficulty.hard,
    );
    expect(
      suggestDifficulty([true, false, true, false]),
      PenaltyDifficulty.medium,
    );
    expect(
      suggestDifficulty([false, false, false, true]),
      PenaltyDifficulty.easy,
    );
  });

  test('stats: streaks, golden once a day, day streak', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await PenaltyStats.load();
    final d1 = DateTime(2026, 12, 7, 10);
    expect(s.goldenAvailable(d1), isTrue);
    await s.markGoldenUsed(d1);
    expect(s.goldenAvailable(DateTime(2026, 12, 7, 23)), isFalse);
    expect(s.goldenAvailable(DateTime(2026, 12, 8, 0, 1)), isTrue);
    await s.recordMatch(true, d1);
    await s.recordMatch(true, d1);
    await s.recordMatch(false, d1);
    expect(s.streak, 0);
    expect(s.bestStreak, 2);
    expect(s.recent, [true, true, false]);
    await s.recordMatch(true, DateTime(2026, 12, 8, 9));
    expect(s.dayStreak(DateTime(2026, 12, 8, 20)), 2);
    expect(s.dayStreak(DateTime(2026, 12, 10)), 0);
  });

  Widget host(Widget child) => MaterialApp(
    theme: ThemeData(extensions: [RelayPalette.dark]),
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );

  testWidgets('page: pills, start, a shot is played and scored', (t) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        PenaltyPage(
          points: GamePoints(),
          random: Random(3),
          clock: () => DateTime(2026, 12, 7, 12),
          dropGoldenBox: false,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('pen_diff_easy')), findsOneWidget);
    expect(find.byKey(const Key('pen_diff_hard')), findsOneWidget);
    expect(find.byKey(const Key('pen_suggest')), findsOneWidget);
    await t.tap(find.byKey(const Key('pen_diff_medium')));
    await t.pump();
    await t.tap(find.byKey(const Key('pen_start')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('pen_golden')), findsOneWidget);
    expect(find.text('اسحب لتسدّد'), findsOneWidget);

    // swipe up-right to shoot
    await t.drag(find.byKey(const Key('pen_field')), const Offset(30, -300));
    await t.pump(const Duration(milliseconds: 100));
    expect(
      find.text('اسحب لتسدّد'),
      findsNothing,
      reason: 'input locked in flight',
    );
    await t.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('pen_note')), findsOneWidget);
    final note = (t.widget(find.byKey(const Key('pen_note'))) as Text).data!;
    expect([
      'هدف!',
      'تصدّى الحارس',
      'القائم! تعتبر ضائعة',
      'طارت برّا',
    ], contains(note));
    // after the pause it is the keeper turn
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.text('اسحب لتتصدّى. شوف وين يميل الضارب'), findsOneWidget);
    await t.drag(find.byKey(const Key('pen_field')), const Offset(-200, -50));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.text('اسحب لتسدّد'), findsOneWidget);
    expect(find.byKey(const Key('pen_score')), findsOneWidget);
  });

  testWidgets('page: a full match records stats and pays coins only on a win', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    GameCoins.shared.debugReset();
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        PenaltyPage(
          points: GamePoints(),
          random: Random(11),
          clock: () => DateTime(2026, 12, 7, 12),
          dropGoldenBox: false,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const Key('pen_start')));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 24; i++) {
      final shoot = find.text('اسحب لتسدّد').evaluate().isNotEmpty;
      final keep = find.text('اسحب لتتصدّى. شوف وين يميل الضارب').evaluate().isNotEmpty;
      if (shoot || keep) {
        await t.drag(
          find.byKey(const Key('pen_field')),
          shoot ? const Offset(0, -300) : const Offset(150, 0),
        );
      }
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 800));
      await t.pump(const Duration(milliseconds: 1000));
    }
    await t.pump(const Duration(seconds: 2));
    // The result dialog's art lives in assets/ (absent in unit-test bundles).
    while (t.takeException() != null) {}
    final prefs = await SharedPreferences.getInstance();
    final recent = prefs.getString('penalty_recent_v1') ?? '';
    expect(recent.length, 1, reason: 'one finished match recorded');
    if (recent == 'W') {
      expect(GameCoins.shared.earned, greaterThanOrEqualTo(15));
    } else {
      expect(GameCoins.shared.earned, 0);
    }
  });
}
