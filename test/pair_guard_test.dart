import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/pair_instinct_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String link = 'none';

  setUp(() {
    link = 'none';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        if (call.method == 'linkState') return link;
        return null;
      },
    );
  });

  testWidgets('linked device: QR flow never shows, page auto-exits', (t) async {
    link = 'linked';
    var done = false;
    await t.pumpWidget(host(PairInstinctPage(
      onDone: () => done = true,
      onSkip: () {},
    )));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('الجهاز مربوط'), findsOneWidget);
    expect(find.text('إنشاء رمز QR للربط'), findsNothing);
    expect(done, isFalse);
    await t.pump(const Duration(seconds: 1));
    expect(done, isTrue);
  });

  testWidgets('unlinked device: QR flow shows normally', (t) async {
    var done = false;
    await t.pumpWidget(host(PairInstinctPage(
      onDone: () => done = true,
      onSkip: () {},
    )));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('ربط جوالك مع إنستينكت'), findsOneWidget);
    expect(find.text('إنشاء رمز QR للربط'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(done, isFalse);
  });
}
