import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/log_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'collection':
            if ((call.arguments as Map)['key'] == 'log') {
              return [
                {'t': 1000000, 'type': 'ذكّرني أصلي العصر', 'info': ''},
                {'t': 2000000, 'type': 'اتصل بماما', 'info': ''},
                {'t': 3000000, 'type': 'افتح المصباح', 'info': ''},
                {'t': 4000000, 'type': 'بلا إيصال', 'info': ''},
              ];
            }
            return [];
          case 'dashboard':
            return {
              'receipts': [
                {'id': 'r1', 'cmd': 'ذكّرني أصلي العصر', 'status': 'executed', 't': 1000500},
                {'id': 'r2', 'cmd': 'اتصل بماما', 'status': 'failed', 'reason': 'muted_dnd', 't': 2000400},
                {'id': 'r3', 'cmd': 'افتح المصباح', 'status': 'failed', 'reason': 'error_TimeoutException', 't': 3000300},
              ],
            };
        }
        return null;
      },
    );
  });

  testWidgets('log rows show receipt status chips with Arabic reasons', (t) async {
    t.view.physicalSize = const Size(900, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: LogPage(onChanged: () {}, onBack: () {}))),
    ));
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text('نُفّذ'), findsOneWidget);
    expect(find.text('فشل · الوضع الصامت / عدم الإزعاج'), findsOneWidget);
    expect(find.text('فشل · خطأ · TimeoutException'), findsOneWidget);
    // No receipt for this row: no fourth chip.
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('فشل'), findsNWidgets(2));
  });
}
