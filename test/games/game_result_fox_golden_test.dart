import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/widgets/game_result_dialog.dart';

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
  testWidgets('fox sky result look (mockup #2)', (tester) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
                    outcome: GameOutcome.win,
                    stars: 3,
                    points: 100,
                    theme: ResultTheme.fox,
                    onRematch: () {},
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final ctx = tester.element(find.text('open'));
      for (final asset in const [
        'assets/images/fox_celebrate.png',
        'assets/images/fox_star.png',
      ]) {
        await precacheImage(AssetImage(asset), ctx);
      }
    });
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 700));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/game_result_fox_sky.png'),
    );
  });
}
