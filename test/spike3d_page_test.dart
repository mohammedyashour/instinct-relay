import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/spike3d_page.dart';

void main() {
  testWidgets('spike page shows controls and an honest load state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Spike3dPage()));
    await tester.pump(const Duration(milliseconds: 300));
    // Flutter GPU is not available in the test VM: the page must report the
    // failure on screen (it is the device diagnostic), never crash.
    expect(find.byKey(const Key('spike_status')), findsOneWidget);
    expect(find.byKey(const Key('spike_fps')), findsOneWidget);
    for (final c in const ['idle', 'run', 'jump', 'slide', 'celebrate']) {
      expect(find.byKey(Key('spike_clip_$c')), findsOneWidget, reason: c);
    }
    expect(find.byKey(const Key('spike_cap')), findsOneWidget);
    expect(find.byKey(const Key('spike_glasses')), findsOneWidget);
    // Items cannot be attached before the model loads.
    final cap = tester.widget<OutlinedButton>(find.byKey(const Key('spike_cap')));
    expect(cap.onPressed, isNull);
  });
}
