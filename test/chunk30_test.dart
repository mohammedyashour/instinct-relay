import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/receipt_view_page.dart';
import 'package:instinct_relay/screens/self_test_page.dart';
import 'package:instinct_relay/screens/xiaomi_setup_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget w) => MaterialApp(theme: ThemeData(extensions: [RelayPalette.dark]), home: Scaffold(body: w));

void main() {
  testWidgets('xiaomi: open calls handlers, done toggles and reports', (t) async {
    var b = 0, a = 0;
    Set<String>? last;
    await t.pumpWidget(host(XiaomiSetupPage(
      onBack: () {},
      openBattery: () async => b++,
      openAppSettings: () async => a++,
      onDoneChanged: (s) => last = s,
    )));
    await t.tap(find.byKey(const Key('xi_open_battery')));
    await t.tap(find.byKey(const Key('xi_open_autostart')));
    await t.tap(find.byKey(const Key('xi_done_battery')));
    await t.pump();
    expect([b, a], [1, 1]);
    expect(last, {'battery'});
  });

  testWidgets('self test: summary and unknown is not ok', (t) async {
    await t.pumpWidget(host(SelfTestPage(
      onBack: () {},
      source: () async => parseSelfTest([
        {'id': 'mic', 'ok': true},
        {'id': 'tts', 'ok': false, 'note': 'x'},
        {'id': 'm', 'ok': true, 'warn': true},
        {'bad': 1},
      ]),
    )));
    await t.tap(find.byKey(const Key('st_run')));
    await t.pumpAndSettle();
    expect(find.text('1 فشل · 1 تحذير'), findsOneWidget);
  });

  testWidgets('self test: source error shows message', (t) async {
    await t.pumpWidget(host(SelfTestPage(onBack: () {}, source: () async => throw Exception('x'))));
    await t.tap(find.byKey(const Key('st_run')));
    await t.pumpAndSettle();
    expect(find.text('تعذّر تشغيل الفحص'), findsOneWidget);
  });

  testWidgets('receipts: newest first and details sheet', (t) async {
    await t.pumpWidget(host(ReceiptViewPage(
      onBack: () {},
      source: () async => [
        {'cmd': 'old', 't': 1000, 'status': 'executed'},
        {'cmd': 'new', 't': 2000, 'status': 'failed', 'reason': 'x'},
      ],
    )));
    await t.pumpAndSettle();
    expect(find.text('فشل'), findsOneWidget);
    await t.tap(find.byKey(const Key('rc_item_0')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rc_detail_text')), findsOneWidget);
  });

  testWidgets('receipts: empty', (t) async {
    await t.pumpWidget(host(ReceiptViewPage(onBack: () {}, source: () async => [])));
    await t.pumpAndSettle();
    expect(find.text('ما في إيصالات'), findsOneWidget);
  });
}
