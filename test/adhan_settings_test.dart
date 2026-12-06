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
            return {'allowed': false};
          case 'nextAlarms':
            return {
              'items': [
                {'label': 'الفجر', 'atMillis': DateTime(2026, 12, 6, 5, 12).millisecondsSinceEpoch},
              ],
            };
        }
        return null;
      },
    );
  });

  testWidgets('adhan page shows warning, next alarm and writes preferences', (t) async {
    t.view.physicalSize = const Size(800, 4200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(AdhanSettingsPage(
      data: const {'adhanOn': true, 'adhanPrayers': '0,2', 'adhanVoice': 'cc0'},
      onChanged: () {},
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('المنبهات الدقيقة غير مسموحة'), findsOneWidget);
    expect(find.text('المنبه القادم: الفجر 05:12'), findsOneWidget);
    await t.tap(find.text('العصر').first);
    await t.pump();
    expect(prefs['adhanPrayers'], '0,2,3');
    await t.tap(find.text('مسألة حسابية'));
    await t.pump();
    expect(prefs['alarmChallenge'], 'math');
    await t.tap(find.text('صعب'));
    await t.pump();
    expect(prefs['challengeLevel'], 'hard');
  });
}
