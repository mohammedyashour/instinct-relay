import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/fanak_wardrobe.dart';
import 'package:instinct_relay/services/fox_attachments.dart';
import 'package:instinct_relay/widgets/fanak_mascot.dart';
import 'package:instinct_relay/widgets/fox_stage_3d.dart';

void main() {
  test('clip map covers every dance and mood', () {
    for (final d in FanakDance.values) {
      expect(FoxClipMap.dance[d], isNotNull);
    }
    for (final m in FanakMood.values) {
      expect(FoxClipMap.mood[m], isNotNull);
    }
    expect(FoxClipMap.dance[FanakDance.victory], 'celebrate');
    expect(FoxClipMap.dance[FanakDance.groove], 'floss');
    expect(FoxClipMap.forState(FanakDance.idle, FanakMood.sleepy), 'sleep');
    expect(FoxClipMap.forState(FanakDance.dabke, FanakMood.sleepy), 'dabke');
  });

  test('attachment registry entries are well formed', () {
    for (final e in FoxAttachments.registry.entries) {
      expect(e.value.id, e.key);
      expect(e.value.asset, startsWith('assets/models/'));
      expect(e.value.sockets, isNotEmpty);
    }
  });

  testWidgets('disabled stage shows the 2D fallback', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FoxStage3D(enabled: false, fallback: Text('2d')),
      ),
    );
    expect(find.byKey(const Key('fox_stage_fallback')), findsOneWidget);
    expect(find.text('2d'), findsOneWidget);
  });

  testWidgets('GPU failure falls back to 2D', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FoxStage3D(
          fallback: const Text('2d'),
          loader: (_) async => throw StateError('no gpu'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('2d'), findsOneWidget);
  });
}
