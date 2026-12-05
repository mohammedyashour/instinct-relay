import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/image_gen_page.dart';
import 'package:instinct_relay/screens/interests_page.dart';
import 'package:instinct_relay/services/interests.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  final prefs = <String, Object?>{};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    prefs.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        calls.add(call.method);
        if (call.method == 'setPreference') {
          prefs[call.arguments['key'] as String] = call.arguments['value'];
          return true;
        }
        if (call.method == 'generateImage') {
          return {'ok': false, 'error': 'وصلت للحد اليومي', 'left': 0};
        }
        return null;
      },
    );
  });

  testWidgets('image page asks for notice first, then shows server error', (t) async {
    await t.pumpWidget(host(ImageGenPage(
      data: const {'imagesLeftToday': 2, 'imagesDailyLimit': 3},
      onBack: () {},
      onChanged: () {},
    )));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('المتبقي اليوم: 2 من 3'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'a red fox');
    await t.tap(find.text('ولّد الصورة'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('قبل أول صورة'), findsOneWidget);
    expect(calls.contains('generateImage'), isFalse);
    await t.tap(find.text('موافق، كمّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(prefs['imageGenNoticeAck'], true);
    expect(calls.contains('generateImage'), isTrue);
    expect(find.text('وصلت للحد اليومي'), findsOneWidget);
  });

  testWidgets('interests page saves selection with the account preference', (t) async {
    var done = 0;
    await t.pumpWidget(host(InterestsPage(onDone: () => done++)));
    await t.tap(find.text('رياضة'));
    await t.tap(find.text('طبخ'));
    await t.pump();
    await t.tap(find.text('حفظ (2)'));
    await t.pump();
    expect(prefs['interests'], ['sports', 'cooking']);
    expect(Interests.done.value, isTrue);
    expect(done, 1);
  });
}
