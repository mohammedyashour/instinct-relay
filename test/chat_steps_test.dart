import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/chat_page.dart';
import 'package:instinct_relay/screens/steps_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  final calls = <String>[];
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
  });

  testWidgets('chat has 3 modes, offline never sends, mirror off by default', (t) async {
    await t.pumpWidget(host(ChatPage(onChanged: () {})));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Instinct'), findsOneWidget);
    expect(find.text('محلي'), findsWidgets);
    expect(find.text('إنترنت'), findsOneWidget);
    expect(find.textContaining('المحادثة مغلقة'), findsOneWidget);
    await t.tap(find.text('محلي').last);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('افتح المحادثة المحلية'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(calls.contains('sendChat'), isFalse);
    expect(calls.contains('phoenixAskText'), isFalse);
  });

  testWidgets('steps page shows values', (t) async {
    await t.pumpWidget(host(StepsPage(
      data: const {'steps': 4200, 'stepMeters': 3100, 'stepKcal': 160},
      onBack: () {},
    )));
    expect(find.text('4200'), findsOneWidget);
    expect(find.text('3100'), findsOneWidget);
    expect(find.text('الهدف 5000 خطوة'), findsOneWidget);
    expect(find.text('تذكير بالهدف'), findsOneWidget);
    expect(find.textContaining('باقي 800'), findsOneWidget);
  });

  testWidgets('steps page: no sensor and not permitted states', (t) async {
    await t.pumpWidget(host(StepsPage(
      data: const {'steps': 0, 'stepsSensor': false},
      onBack: () {},
    )));
    expect(find.textContaining('ما فيه حساس خطوات'), findsOneWidget);
    expect(find.text('تفعيل عدّاد الخطوات'), findsNothing);
    await t.pumpWidget(host(StepsPage(
      data: const {'steps': 0, 'stepsSensor': true, 'stepsPermitted': false},
      onBack: () {},
    )));
    await t.scrollUntilVisible(find.text('تفعيل عدّاد الخطوات'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('تفعيل عدّاد الخطوات'), findsOneWidget);
  });

  testWidgets('chat composer shows the mic when Phoenix is available', (t) async {
    var opened = 0;
    await t.pumpWidget(host(ChatPage(onChanged: () {}, onOpenPhoenix: () => opened++)));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byIcon(Icons.mic_rounded));
    expect(opened, 1);
  });
}
