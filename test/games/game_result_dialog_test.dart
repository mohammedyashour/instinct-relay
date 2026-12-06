import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/widgets/game_result_dialog.dart';

Future<void> _openResult(
  WidgetTester tester, {
  required GameOutcome outcome,
  int stars = 3,
  int points = 50,
  ResultTheme theme = ResultTheme.party,
  VoidCallback? onRematch,
}) async {
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: _DiskAssets(),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showGameResult(
                  context,
                  outcome: outcome,
                  stars: stars,
                  points: points,
                  theme: theme,
                  onRematch: onRematch,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Serves the exact-art PNGs from disk so tests can run before the assets are
/// declared in pubspec (pubspec is owned by the backend; the declarations ride
/// with this chunk's build notes).
class _DiskAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    try {
      final bytes = await File(key).readAsBytes();
      return ByteData.view(bytes.buffer);
    } on FileSystemException {
      return rootBundle.load(key);
    }
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      File(key).readAsString();
}

void main() {
  testWidgets('win: celebration title, three stars, points chip', (
    tester,
  ) async {
    await _openResult(tester, outcome: GameOutcome.win);
    expect(find.byKey(const Key('game_result_dialog')), findsOneWidget);
    expect(find.text('ممتاز! 3 نجوم'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNWidgets(3));
    expect(find.byKey(const Key('game_result_perfect_fx')), findsOneWidget);
    expect(find.textContaining('+50'), findsOneWidget);
  });

  testWidgets('win with 2 stars fills exactly two', (tester) async {
    await _openResult(tester, outcome: GameOutcome.win, stars: 2);
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(find.text('مبروك الفوز!'), findsOneWidget);
    expect(find.byKey(const Key('game_result_perfect_fx')), findsNothing);
  });

  testWidgets('loss: honest title, no points chip, encouragement', (
    tester,
  ) async {
    await _openResult(tester, outcome: GameOutcome.loss, stars: 0, points: 0);
    expect(find.text('خسرت هالجولة'), findsOneWidget);
    expect(find.byKey(const Key('game_result_points')), findsNothing);
    expect(find.text('جرّب مرة ثانية، بتقدر!'), findsOneWidget);
  });

  testWidgets('draw: draw title and its points', (tester) async {
    await _openResult(tester, outcome: GameOutcome.draw, stars: 1, points: 5);
    expect(find.text('تعادل!'), findsOneWidget);
    expect(find.textContaining('+5'), findsOneWidget);
  });

  testWidgets(
    'buttons are stacked, not overlapping, and points pill is clear',
    (tester) async {
      await _openResult(tester, outcome: GameOutcome.win, onRematch: () {});
      final a = tester.getRect(find.byKey(const Key('game_result_rematch')));
      final b = tester.getRect(find.byKey(const Key('game_result_close')));
      final pill = tester.getRect(find.byKey(const Key('game_result_points')));
      expect(a.overlaps(b), isFalse);
      expect(pill.bottom, lessThanOrEqualTo(a.top));
      expect(a.height, greaterThanOrEqualTo(52));
    },
  );

  testWidgets('rematch button pops and fires the callback', (tester) async {
    var rematches = 0;
    await _openResult(
      tester,
      outcome: GameOutcome.win,
      onRematch: () => rematches++,
    );
    await tester.tap(find.byKey(const Key('game_result_rematch')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(rematches, 1);
    expect(find.byKey(const Key('game_result_dialog')), findsNothing);
  });
  testWidgets('every game theme shows its own hero badge', (tester) async {
    for (final entry in const {
      ResultTheme.trophy: '🏆',
      ResultTheme.party: '🎉',
    }.entries) {
      await _openResult(tester, outcome: GameOutcome.win, theme: entry.key);
      expect(find.byKey(const Key('game_result_hero')), findsOneWidget);
      expect(find.text(entry.value), findsOneWidget, reason: entry.key.name);
      await tester.tap(find.byKey(const Key('game_result_close')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }
  });

  testWidgets(
    'champion: exact art ribbon, star art and coins, no emoji title',
    (tester) async {
      await _openResult(
        tester,
        outcome: GameOutcome.win,
        theme: ResultTheme.champion,
      );
      expect(find.byKey(const Key('game_result_hero')), findsOneWidget);
      expect(find.byKey(const Key('game_result_title_image')), findsOneWidget);
      expect(find.byKey(const Key('game_result_coins')), findsOneWidget);
      // Title text is carried by the ribbon artwork, not a Text widget.
      expect(find.text('مبروك الفوز!'), findsNothing);
      // Filled stars render as the gold-star artwork.
      expect(find.text('⭐'), findsNothing);
      await tester.tap(find.byKey(const Key('game_result_close')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    },
  );

  testWidgets('champion loss: text title returns, hero dimmed', (tester) async {
    await _openResult(
      tester,
      outcome: GameOutcome.loss,
      stars: 0,
      points: 0,
      theme: ResultTheme.champion,
    );
    expect(find.text('خسرت هالجولة'), findsOneWidget);
    expect(find.byKey(const Key('game_result_title_image')), findsNothing);
  });

  testWidgets('fox: sky card with art fox, art stars, no emoji hero', (
    tester,
  ) async {
    await _openResult(
      tester,
      outcome: GameOutcome.win,
      stars: 3,
      theme: ResultTheme.fox,
      onRematch: () {},
    );
    expect(find.text('🦊'), findsNothing);
    expect(find.text('مبروك الفوز!'), findsOneWidget);
    expect(find.byKey(const Key('game_result_title')), findsOneWidget);
    expect(find.byKey(const Key('game_result_hero')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('game_result_star_$i')), findsOneWidget);
    }
    expect(find.byKey(const Key('game_result_points')), findsOneWidget);
    expect(find.byKey(const Key('game_result_rematch')), findsOneWidget);
    expect(find.byKey(const Key('game_result_close')), findsOneWidget);
  });
}
