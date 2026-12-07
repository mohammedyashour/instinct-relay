import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/box_sequence.dart';
import 'package:instinct_relay/services/box_sounds.dart';
import 'package:instinct_relay/services/game_coins.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:instinct_relay/widgets/chest_open_sequence.dart';

class RecSink implements BoxSoundSink {
  final cues = <BoxCue>[];
  int stops = 0;
  @override
  void play(BoxCue cue) => cues.add(cue);
  @override
  void stopLoop() => stops++;
  @override
  void dispose() {}
}

void main() {
  test('phases follow the timeline', () {
    expect(boxPhaseAt(null), BoxPhase.idle);
    expect(boxPhaseAt(0), BoxPhase.rattle);
    expect(boxPhaseAt(BoxTimings.openingAt - 1), BoxPhase.rattle);
    expect(boxPhaseAt(BoxTimings.openingAt), BoxPhase.opening);
    expect(boxPhaseAt(BoxTimings.burstAt), BoxPhase.opening);
    expect(boxPhaseAt(BoxTimings.revealAt), BoxPhase.reveal);
  });

  test(
    'burst, pop and haptic moment sit on the clip lid pop, not the start',
    () {
      expect(BoxTimings.burstAt, BoxTimings.openingAt + 500);
      expect(
        cuesBetween(
          BoxTimings.openingAt,
          BoxTimings.burstAt - 1,
          premium: false,
        ),
        isEmpty,
      );
      expect(
        cuesBetween(BoxTimings.burstAt - 1, BoxTimings.burstAt, premium: false),
        [BoxCue.burst, BoxCue.pop],
      );
    },
  );

  test('glow is 0 before the burst and back to exactly 0 by 1.3s', () {
    expect(glowAt(null), 0);
    expect(glowAt(BoxTimings.burstAt - 1), 0);
    expect(glowAt(BoxTimings.burstAt + 120), closeTo(1, 1e-9));
    expect(glowAt(BoxTimings.burstAt + 600), inExclusiveRange(0, 1));
    expect(glowAt(BoxTimings.burstAt + BoxTimings.glowFadeMs), 0);
    expect(glowAt(BoxTimings.burstAt + 5000), 0);
    expect(
      BoxTimings.burstAt + BoxTimings.glowFadeMs,
      lessThanOrEqualTo(BoxTimings.openingAt + 1450 + 50),
    );
  });

  test('cues fire once each, premium only picks the premium reveal', () {
    final all = <BoxCue>[];
    var last = -1;
    for (var t = 0; t <= BoxTimings.revealAt + 100; t += 16) {
      all.addAll(cuesBetween(last, t, premium: false));
      last = t;
    }
    expect(all, [
      BoxCue.tap,
      BoxCue.rattle,
      BoxCue.burst,
      BoxCue.pop,
      BoxCue.whoosh,
      BoxCue.revealEveryday,
    ]);
    expect(
      cuesBetween(BoxTimings.revealAt - 1, BoxTimings.revealAt, premium: true),
      [BoxCue.revealPremium],
    );
  });

  test('tier -> box asset: surprise and treasure, others fall back', () {
    expect(
      boxAssetForTier('chest_surprise'),
      endsWith('item_box_surprise.glb'),
    );
    expect(
      boxAssetForTier('chest_treasure'),
      endsWith('item_box_treasure.glb'),
    );
    expect(boxAssetForTier('unknown'), kBoxDefault);
    expect(
      kBoxAssetForTier.values.any(
        (a) =>
            a.contains('bag') || a.contains('capsule') || a.contains('fanous'),
      ),
      isFalse,
    );
  });

  test('every cue maps to a wav name from the shipped bundle', () {
    const shipped = {
      'card_whoosh',
      'box_reveal_everyday',
      'box_idle_twinkle',
      'box_rattle_loop',
      'box_reveal_premium',
      'box_burst_shimmer',
      'box_tap',
      'box_pop',
    };
    expect(BoxCue.values.map((c) => c.file).toSet(), shipped);
  });

  test('reward rarity: outfit by price, coins and discount by thresholds', () {
    expect(rewardRarity(ChestReward.points(100)), ItemRarity.common);
    expect(rewardRarity(ChestReward.points(300)), ItemRarity.rare);
    expect(rewardRarity(ChestReward.points(500)), ItemRarity.legendary);
    expect(rewardRarity(ChestReward.discount(30)), ItemRarity.rare);
    expect(rewardRarity(ChestReward.discount(50)), ItemRarity.legendary);
    expect(isPremiumReveal(ItemRarity.legendary), isTrue);
    expect(isPremiumReveal(ItemRarity.rare), isFalse);
  });

  testWidgets('sequence: waits for tap, plays cues, closes at reveal', (
    t,
  ) async {
    final sink = RecSink();
    var closed = false;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              key: const Key('go'),
              onPressed: () async {
                await showDialog<void>(
                  context: c,
                  builder: (_) => ChestOpenSequence(
                    tier: kChestCatalog.first,
                    reward: ChestReward.points(100),
                    sounds: sink,
                    enable3d: false,
                  ),
                );
                closed = true;
              },
              child: const Text('x'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('go')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('اضغط لفتح الصندوق'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(sink.cues, isEmpty, reason: 'nothing plays before the tap');
    expect(closed, isFalse);

    await t.tap(find.byKey(const Key('box_tap_area')));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpAndSettle();
    expect(sink.cues.first, BoxCue.tap);
    expect(sink.cues, contains(BoxCue.burst));
    expect(sink.cues.last, BoxCue.revealEveryday);
    expect(sink.stops, greaterThan(0));
    expect(closed, isTrue);
  });
}
