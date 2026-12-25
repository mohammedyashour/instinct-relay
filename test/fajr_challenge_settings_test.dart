import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/adhan_settings_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  const channel = MethodChannel('com.instinct.relay/app');
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'setPreference' ? true : <String, dynamic>{};
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> open(
    WidgetTester t, {
    String mode = 'math',
    double scale = 1,
  }) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildRelayTheme(Brightness.light),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
        home: AdhanSettingsPage(
          data: {
            'fajrAlarmOn': true,
            'alarmChallenge': mode,
            'challengeLevel': 'medium',
          },
          onChanged: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<Finder> reveal(WidgetTester t, String label) async {
    final finder = find.text(label).hitTestable();
    await t.dragUntilVisible(
      finder,
      find.byType(ListView),
      const Offset(0, -140),
    );
    await t.pumpAndSettle();
    return finder;
  }

  bool selected(WidgetTester t, Finder label) => t
      .widgetList<Semantics>(
        find.ancestor(of: label, matching: find.byType(Semantics)),
      )
      .any((sem) => sem.properties.selected == true);

  testWidgets(
    'swipe and Sudoku are optional persisted Fajr challenge choices',
    (t) async {
      await open(t);
      final swipe = await reveal(t, 'السحب');
      await t.tap(swipe);
      await t.pumpAndSettle();
      expect(selected(t, swipe), isTrue);
      final sudoku = await reveal(t, 'سودوكو مصغّرة');
      await t.tap(sudoku);
      await t.pumpAndSettle();
      expect(selected(t, sudoku), isTrue);
      expect(selected(t, swipe), isFalse);
      expect(
        calls.where((c) => c.method == 'setPreference').map((c) => c.arguments),
        [
          {'key': 'alarmChallenge', 'value': 'swipe'},
          {'key': 'alarmChallenge', 'value': 'sudoku'},
        ],
      );
      expect(calls.any((c) => c.method == 'testChallengeAlarm'), isFalse);
    },
  );

  testWidgets('saved Sudoku remains selected in RTL at 200% text', (t) async {
    await open(t, mode: 'sudoku', scale: 2);
    final sudoku = await reveal(t, 'سودوكو مصغّرة');
    expect(selected(t, sudoku), isTrue);
    expect(t.takeException(), isNull);
    expect(calls.any((c) => c.method == 'setPreference'), isFalse);
  });
}
