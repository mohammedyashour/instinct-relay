import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/notifications_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'golden_support.dart';

void main() {
  testWidgets('notifications page design look', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        if (call.method == 'collection') {
          final key = (call.arguments as Map)['key'];
          if (key == 'rem') {
            return [
              {'due': now - 600000, 'text': 'موعد الدواء', 'done': false},
              {'due': now - 86400000, 'text': 'اجتماع الفريق', 'done': true},
            ];
          }
          return [
            {'t': now - 1200000, 'type': 'أمر من الجهاز', 'info': 'فتح الكاميرا'},
            {'t': now - 90000000, 'type': 'نشاط', 'info': 'تم ربط الجهاز'},
          ];
        }
        return null;
      },
    );
    await loadCairo();
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: NotificationsPage(onBack: () {})),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await settleImages(t);
    await expectLater(
      find.byType(NotificationsPage),
      matchesGoldenFile('goldens/notifications_page.png'),
    );
  });
}
