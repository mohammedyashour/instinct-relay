import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/phoenix_siri_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = <String, Object?>{};
  final calls = <String>[];
  var optIn = false;
  var gemKey = '';

  setUp(() {
    prefs.clear();
    calls.clear();
    optIn = false;
    gemKey = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'dashboard':
            return {'creditsLimit': 20, 'creditsLeft': 17, 'creditsOptIn': optIn};
          case 'phoenixState':
            return {'state': 'idle', 'gemKey': gemKey};
          case 'setPreference':
            prefs[call.arguments['key'] as String] = call.arguments['value'];
            if (call.arguments['key'] == 'creditsOptIn') optIn = call.arguments['value'] == true;
            return true;
          case 'phoenixAskText':
            return {'ok': true, 'answer': 'تمام'};
        }
        return null;
      },
    );
  });

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: PhoenixSiriPage(onBack: () {})),
    ));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('no key: asking uses default API after one privacy notice', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await open(t);
    await t.enterText(find.byType(TextField).last, 'مرحبا');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(calls, isNot(contains('phoenixAskText')));
    await t.tap(find.text('موافق، فعّل'));
    await t.pump(const Duration(milliseconds: 400));
    expect(prefs['creditsOptIn'], true);
    expect(calls, contains('phoenixAskText'));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('own key saved: no notice, straight to native', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    gemKey = 'abc';
    await open(t);
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField).last, 'مرحبا');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, contains('phoenixAskText'));
    await t.pumpWidget(const SizedBox());
  });
}
