import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/adhan_settings_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = <String, Object?>{};

  setUp(() {
    prefs.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'setPreference':
            prefs[call.arguments['key'] as String] = call.arguments['value'];
            return true;
          case 'exactAlarmStatus':
            return {'allowed': true};
          case 'nextAlarms':
            return {'items': []};
        }
        return null;
      },
    );
  });

  testWidgets('rhythm card writes adhanRhythm prefs and flip silence toggles', (t) async {
    t.view.physicalSize = const Size(800, 7000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(AdhanSettingsPage(
      data: const {
        'adhanOn': true,
        'adhanRhythmOn': true,
        'adhanRhythmPre': 10,
        'adhanRhythmAfter': '4:20',
        'adhanFlipSilence': true,
      },
      onChanged: () {},
    )));
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('الإيقاع اليومي'), findsOneWidget);
    await t.ensureVisible(find.text('تذكير قبل الأذان بـ'));
    await t.pump();

    // Pre chips: 15 د appears in the pre row first.
    await t.tap(find.text('15 د').first);
    await t.pump();
    expect(prefs['adhanRhythmPre'], 15);

    // After chips: 45 د exists once per prayer; المغرب is the 4th row (index 3).
    await t.ensureVisible(find.text('تذكير بعد الصلاة بـ'));
    await t.pump();
    await t.tap(find.text('45 د').at(3));
    await t.pump();
    expect(prefs['adhanRhythmAfter'], '4:45');

    // Flip-to-silence switch.
    await t.ensureVisible(find.text('اقلب الجوال لإسكات الأذان'));
    await t.pump();
    await t.tap(find.text('اقلب الجوال لإسكات الأذان'));
    await t.pump();
    expect(prefs['adhanFlipSilence'], false);
  });

  testWidgets('rhythm defaults: off, pre 10, after 4:20, flip on', (t) async {
    t.view.physicalSize = const Size(800, 7000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(AdhanSettingsPage(data: const {}, onChanged: () {})));
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text('الإيقاع اليومي'));
    await t.pump();
    // Rhythm off: pre chips disabled, and المغرب 20 د is the default after value.
    expect(find.text('الإيقاع اليومي'), findsOneWidget);
    expect(find.text('20 د'), findsNWidgets(5));
    await t.tap(find.text('15 د').first);
    await t.pump();
    expect(prefs.containsKey('adhanRhythmPre'), isFalse);
  });
}
