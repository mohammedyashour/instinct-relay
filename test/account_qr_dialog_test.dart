import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/account_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String link = 'none';

  setUp(() {
    link = 'none';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'linkState':
            return link;
          case 'authState':
            return {'signedIn': true, 'linked': false, 'email': 'm@example.com'};
          case 'getProfile':
            return <String, dynamic>{};
          case 'getMirror':
            return false;
          case 'accountAction':
            return {'ok': true, 'blob': 'blob-1'};
        }
        return null;
      },
    );
  });

  testWidgets('QR dialog closes itself once the link is confirmed', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(
        body: SafeArea(
          child: AccountPage(
            onBack: () {},
            onOpenAuth: (_) {},
            onChanged: () {},
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text('إصدار QR وإرساله لواتساب إنستينكت'));
    await t.pump();
    await t.tap(find.text('إصدار QR وإرساله لواتساب إنستينكت'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('رمز QR لربط إنستينكت'), findsOneWidget);
    expect(find.text('بانتظار استلام إنستينكت للرمز…'), findsOneWidget);

    link = 'linked';
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('رمز QR لربط إنستينكت'), findsNothing,
        reason: 'dialog closed itself on the linked event');
  });
}
