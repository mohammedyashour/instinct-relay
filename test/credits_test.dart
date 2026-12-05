import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/phoenix_siri_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = <String, Object?>{};

  setUp(() {
    prefs.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'dashboard':
            return {'creditsLimit': 20, 'creditsLeft': 17, 'creditsOptIn': false};
          case 'phoenixState':
            return {'state': 'idle'};
          case 'setPreference':
            prefs[call.arguments['key'] as String] = call.arguments['value'];
            return true;
        }
        return null;
      },
    );
  });

  testWidgets('credits switch shows notice first, then saves opt-in', (t) async {
    t.view.physicalSize = const Size(900, 4200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: PhoenixSiriPage(onBack: () {})),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byIcon(Icons.tune_rounded));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('المتبقي اليوم: 17 من 20'), findsOneWidget);
    await t.ensureVisible(find.text('رصيد Gemini المجاني'));
    await t.pump();
    await t.tap(find.text('رصيد Gemini المجاني'), warnIfMissed: true);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Google Gemini'), findsWidgets);
    expect(prefs.containsKey('creditsOptIn'), isFalse);
    await t.tap(find.text('موافق، فعّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(prefs['creditsOptIn'], true);
  });
}
