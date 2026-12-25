import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/reminder_health_page.dart';

void main() {
  const channel = MethodChannel('com.instinct.relay/app');
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> mount(WidgetTester t, {double scale = 1}) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
        home: const ReminderHealthPage(),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('unknown channels and blocked app are not shown as allowed', (
    t,
  ) async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {
        'notifications': false,
        'exactApplicable': false,
        'wirdChannel': false,
        'batteryExempt': false,
      },
    );
    await mount(t, scale: 2);
    expect(find.text('غير مسموح بها'), findsOneWidget);
    expect(find.text('لم تُنشأ بعد أو غير معروفة'), findsWidgets);
    await t.scrollUntilVisible(find.text('جدول إشعار تجربة للورد'), 330);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'test is explicit, settings use native routing and results refresh',
    (t) async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'reminderHealth') {
          return {
            'notifications': true,
            'exactApplicable': true,
            'exact': false,
          };
        }
        return call.method == 'reminderTestAlert';
      });
      await mount(t);
      expect(calls.any((c) => c.method == 'reminderTestAlert'), isFalse);
      final settings = find.text('إعدادات الإشعارات');
      await t.scrollUntilVisible(settings, 200);
      await t.tap(settings);
      await t.pumpAndSettle();
      expect(calls.last.arguments, {'kind': 'notifications'});
      expect(
        find.text('افتح إعدادات الجهاز ← التطبيقات ← Relay ← الإشعارات.'),
        findsOneWidget,
      );
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      final test = find.text('جدول إشعار تجربة للورد');
      await t.scrollUntilVisible(test, 300);
      await t.ensureVisible(test);
      await t.tap(test);
      await t.pumpAndSettle();
      expect(calls.where((c) => c.method == 'reminderTestAlert').length, 1);
      expect(calls.last.method, 'reminderHealth');
      expect(find.text('تحدّد موعد تجربة بعد حوالي دقيقة.'), findsOneWidget);
    },
  );
}
