import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/sound_check_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('sound check page lists every sound and both stream paths', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: SoundCheckPage()),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.text('فحص الأصوات'), findsOneWidget);
    // Both audio paths are selectable.
    expect(find.byKey(const Key('snd_stream_media')), findsOneWidget);
    expect(find.byKey(const Key('snd_stream_alarm')), findsOneWidget);
    // 7 dances, 11 game effects, 1 adhan preview.
    expect(find.byKey(const Key('snd_dance_happyBounce')), findsOneWidget);
    expect(find.byKey(const Key('snd_dance_dabke')), findsOneWidget);
    expect(find.byKey(const Key('snd_dance_backflip')), findsOneWidget);
    for (final k in const [
      'win',
      'loss',
      'draw',
      'xo_tap',
      'chess_move',
      'chess_capture',
      'bingo_daub',
      'bingo_line',
      'mem_flip',
      'mem_match',
      'mem_mismatch',
    ]) {
      expect(find.byKey(Key('snd_$k')), findsOneWidget, reason: k);
    }
    expect(find.byKey(const Key('snd_adhan_media')), findsOneWidget);
    expect(find.byKey(const Key('snd_adhan_alarm')), findsOneWidget);
    expect(find.textContaining('مسار المنبّه ⏰'), findsOneWidget);

    // Switching to the alarm path explains itself.
    await tester.tap(find.byKey(const Key('snd_stream_alarm')));
    await tester.pump();
    expect(find.textContaining('مسار المنبّه'), findsWidgets);
  });
}
