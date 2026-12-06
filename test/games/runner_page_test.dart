import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/runner/runner_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('runner page shows an honest state when the GPU is missing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: RunnerPage()));
    await tester.pump(const Duration(milliseconds: 300));
    // Flutter GPU is unavailable in the test VM: the page must show the
    // failure text instead of crashing. Real behavior is device-only.
    expect(find.byKey(const Key('runner_status')), findsOneWidget);
    expect(find.byKey(const Key('runner_pause')), findsOneWidget);
    expect(find.byKey(const Key('runner_score')), findsOneWidget);
  });
}
