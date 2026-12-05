import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/pair_instinct_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:instinct_relay/services/link_token.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String link = 'none';
  bool pending = true;
  var linkCalls = 0;

  setUp(() {
    LinkToken.reset();
    link = 'none';
    pending = true;
    linkCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'linkState':
            return link;
          case 'bootPending':
            return pending;
          case 'accountAction':
            linkCalls++;
            return {'ok': true, 'blob': 'blob-$linkCalls'};
        }
        return null;
      },
    );
  });

  Future<void> openPage(WidgetTester t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(PairInstinctPage(onDone: () {}, onSkip: () {})));
    await t.pump(const Duration(milliseconds: 200));
  }

  testWidgets('rotation never re-issues a token after the link is confirmed', (t) async {
    await openPage(t);
    await t.tap(find.text('إنشاء رمز QR للربط'));
    await t.pump(const Duration(milliseconds: 200));
    expect(linkCalls, 1);
    // The link completes while the pending flag stays true (server lag).
    link = 'linked';
    // Run past the 5-minute rotation boundary.
    for (var i = 0; i < 310; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(linkCalls, 1, reason: 'no new token after linking');
    expect(find.textContaining('تم الربط مع إنستينكت'), findsOneWidget);
  });

  testWidgets('rotation still works while unlinked', (t) async {
    await openPage(t);
    await t.tap(find.text('إنشاء رمز QR للربط'));
    await t.pump(const Duration(milliseconds: 200));
    expect(linkCalls, 1);
    for (var i = 0; i < 305; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(linkCalls, greaterThan(1), reason: 'unlinked codes keep rotating');
  });

  testWidgets('generate button never issues when already linked mid-session', (t) async {
    await openPage(t);
    link = 'linked';
    await t.tap(find.text('إنشاء رمز QR للربط'));
    await t.pump(const Duration(milliseconds: 200));
    expect(linkCalls, 0);
    expect(find.textContaining('تم الربط مع إنستينكت'), findsOneWidget);
  });
}
