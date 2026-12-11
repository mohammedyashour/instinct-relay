import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/quran_wird_page.dart';
import 'package:instinct_relay/services/quran_wird.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('local day, page boundaries, duplicates, and reading ranges', () async {
    SharedPreferences.setMockInitialValues({});
    var today = DateTime(2026, 12, 12, 23, 59);
    QuranWird.now = () => today;
    addTearDown(() => QuranWird.now = DateTime.now);
    expect(await QuranWird.mark(2, 1), isFalse);
    await QuranWird.goal(6, false);
    expect(await QuranWird.pageOf(2, 5), 2);
    expect(await QuranWird.pageOf(2, 6), 3);
    expect(await QuranWird.pageOf(67, 1), 562);
    expect(await QuranWird.pageOf(114, 6), 604);
    expect(await QuranWird.mark(2, 4, 7), isTrue);
    expect(await QuranWird.mark(2, 5, 6), isFalse);
    expect((await QuranWird.read()).count, 4);
    await QuranWird.goal(3, true);
    expect((await QuranWird.read()).count, 0);
    expect(await QuranWird.mark(2, 5), isTrue);
    expect(await QuranWird.mark(2, 4), isFalse);
    expect(await QuranWird.mark(2, 6), isTrue);
    expect((await QuranWird.read()).count, 2);
    today = today.add(const Duration(minutes: 2));
    expect((await QuranWird.read()).count, 0);
    expect((await QuranWird.read()).target, 3);
  });

  testWidgets(
    'starts off, requests a chosen time, shows blocked permission, and turns off',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      final saves = <Map>[];
      var enabled = false;
      var minutes = -1;
      final calls =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      calls.setMockMethodCallHandler(
        const MethodChannel('com.instinct.relay/app'),
        (call) async {
          if (call.method == 'quranWirdSet') {
            final params = call.arguments as Map;
            saves.add(params);
            enabled = params['enabled'] as bool;
            minutes = params['minutes'] as int;
          }
          return {'enabled': enabled, 'minutes': minutes, 'canNotify': false};
        },
      );
      await t.pumpWidget(
        const MaterialApp(home: QuranWirdPage(onContinue: _noop)),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await t.tap(find.text('حدّد هدفك'));
      await t.pumpAndSettle();
      await t.tap(find.text('صفحات'));
      await t.enterText(find.byType(TextFormField), '٣');
      await t.tap(find.text('حفظ'));
      await t.pumpAndSettle();
      expect(find.text('٠ من ٣ صفحة'), findsOneWidget);
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(saves, isEmpty);
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      await t.tap(find.text('حفظ'));
      await t.pumpAndSettle();
      expect((saves.single['minutes'] as int), inInclusiveRange(0, 1439));
      expect(saves.single['enabled'], isTrue);
      await t.ensureVisible(find.text('فعّل الإشعارات'));
      expect(find.text('فعّل الإشعارات'), findsOneWidget);
      await t.ensureVisible(find.byType(SwitchListTile));
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(saves.last['enabled'], isFalse);
      expect(t.takeException(), isNull);
    },
  );
}

void _noop() {}
