import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/quran_wird_page.dart';
import 'package:instinct_relay/main.dart';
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
      var settingsOpens = 0;
      var minutes = -1;
      final calls =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      calls.setMockMethodCallHandler(
        const MethodChannel('com.instinct.relay/app'),
        (call) async {
          if (call.method == 'quranWirdNotificationSettings') settingsOpens++;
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
      await t.pumpAndSettle();
      await t.tap(find.text('فعّل الإشعارات'));
      await t.pumpAndSettle();
      expect(settingsOpens, 1);
      await t.ensureVisible(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(saves.last['enabled'], isFalse);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('notification route opens Wird in the signed-in app shell', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var pending = true;
    final calls =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    calls.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        if (call.method == 'authState')
          return {'signedIn': true, 'profileDone': true};
        if (call.method == 'dashboard') return <String, dynamic>{};
        if (call.method == 'quranWirdState')
          return {'enabled': true, 'minutes': 1140, 'canNotify': true};
        if (call.method == 'takeRoute' && pending) {
          pending = false;
          return 'quran_wird';
        }
        return null;
      },
    );
    await t.pumpWidget(
      MaterialApp(
        home: RelayShell(
          themeMode: ThemeMode.light,
          onThemeChanged: (_) {},
          onToggleTheme: _noop,
        ),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 400));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
    }
    expect(find.byType(QuranWirdPage), findsOneWidget);
    expect(find.text('تذكير الورد اليومي'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('quran-wird')), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}

void _noop() {}
