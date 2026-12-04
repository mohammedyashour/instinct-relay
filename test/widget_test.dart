import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/main.dart';

void main() {
  const channel = MethodChannel('com.instinct.relay/app');

  late bool serviceEnabled;
  late List<Map<String, dynamic>> chat;
  late List<Map<String, dynamic>> reminders;
  late List<Map<String, dynamic>> logs;
  late Map<String, dynamic> habits;
  late int points;
  late String uiTheme;

  Future<void> pumpUi(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  setUp(() {
    serviceEnabled = true;
    points = 160;
    uiTheme = 'system';
    chat = [
      {'in': true, 'text': 'أهلاً! كيف بقدر أساعدك اليوم؟', 't': 1700000000000},
    ];
    reminders = [
      {
        'text': 'مراجعة التقرير',
        'due': (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600,
        'done': false,
        'mode': 'notify',
      },
      {
        'text': 'اتصال سريع',
        'due': (DateTime.now().millisecondsSinceEpoch ~/ 1000) - 3600,
        'done': true,
        'mode': 'notify',
      },
    ];
    logs = [
      {'type': 'تنبيه', 'info': 'تم تفعيل الخدمة', 't': 1700000000000},
    ];
    habits = {
      'p': {'state': 1, 'streak': 4, 'name': 'الصلاة بوقتها'},
      's': {'state': 0, 'streak': 2, 'name': '11,000 خطوة'},
      'g': {'state': 2, 'streak': 3, 'name': 'النادي'},
      'm': {'state': 0, 'streak': 1, 'name': 'تسجيل الوجبات'},
    };

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'dashboard':
              return {
                'serviceEnabled': serviceEnabled,
                'screenMode': false,
                'lastOk': DateTime.now().millisecondsSinceEpoch,
                'lastError': '',
                'lastCommand': 'عرض المواقيت',
                'points': points,
                'uiTheme': uiTheme,
                'habits': habits,
                'reminders': reminders,
                'prayer': {
                  'city': 'غزة',
                  'names': ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'],
                  'times': ['04:45', '06:10', '12:05', '15:15', '17:45', '19:05'],
                },
                'focusEnabled': false,
                'prayerEnabled': true,
                'pollMs': 30000,
                'alarmMs': 60000,
                'alarmVol': 0,
                'city': 0,
                'ttsLang': 'ar',
                'ttsRate': 0.95,
              };
            case 'collection':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              return switch (args['key']) {
                'chat' => chat,
                'rem' => reminders,
                'log' => logs,
                _ => <Map<String, dynamic>>[],
              };
            case 'saveCollection':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              if (args['key'] == 'rem') {
                reminders = (args['items'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
              }
              return true;
            case 'sendChat':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              chat.add({
                'in': false,
                'text': args['text'],
                't': DateTime.now().millisecondsSinceEpoch,
              });
              return true;
            case 'toggleService':
              serviceEnabled = !serviceEnabled;
              return serviceEnabled;
            case 'setHabit':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              final key = args['key'] as String;
              final state = args['state'] as int;
              (habits[key] as Map)['state'] = state;
              if (state == 1) points += 10;
              return {'serviceEnabled': serviceEnabled, 'points': points, 'habits': habits};
            case 'setPreference':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              if (args['key'] == 'ui_theme') uiTheme = args['value'].toString();
              return true;
            case 'memory':
              return {
                'at': 1700000000,
                'items': [
                  {'section': 'العمل', 'text': 'اجتماع الفريق كل أحد'},
                  {'section': 'الصحة', 'text': 'شرب 2 لتر ماء يومياً'},
                ],
              };
            default:
              return true;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('Home dashboard matches redesign and navigates all screens', (
    tester,
  ) async {
    await tester.pumpWidget(const InstinctRelayApp());
    await pumpUi(tester);

    expect(find.text('كل يومك'), findsOneWidget);
    expect(find.text('بمكان واحد'), findsOneWidget);
    expect(find.text('اتصال إنستينكت'), findsOneWidget);
    expect(find.text('متصل'), findsOneWidget);
    expect(find.text('القائمة العائلية'), findsOneWidget);
    expect(find.textContaining('مواقيت الصلاة · غزة'), findsOneWidget);

    // Toggle service via connection card
    await tester.tap(find.text('اتصال إنستينكت'));
    await pumpUi(tester);
    expect(serviceEnabled, isFalse);
    expect(find.text('متوقف'), findsOneWidget);

    // Scroll to sections and open Log page
    await tester.scrollUntilVisible(
      find.text('سجل الأوامر'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('سجل الأوامر'));
    await pumpUi(tester);
    await tester.tap(find.text('سجل الأوامر'));
    await pumpUi(tester);
    expect(find.text('تم تفعيل الخدمة'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);
    expect(find.text('كل يومك'), findsOneWidget);

    // Open Chat from Hero CTA and send a message
    await tester.tap(find.text('لنبدأ معاً'));
    await pumpUi(tester);
    expect(find.text('أهلاً! كيف بقدر أساعدك اليوم؟'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'مرحبا فنك');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await pumpUi(tester);
    expect(find.text('مرحبا فنك'), findsOneWidget);

    // Navigate via bottom bar to Memory and filter
    await tester.tap(find.text('الذاكرة').last);
    await pumpUi(tester);
    expect(find.text('اجتماع الفريق كل أحد'), findsOneWidget);
    await tester.tap(find.text('الصحة').first);
    await pumpUi(tester);
    expect(find.text('اجتماع الفريق كل أحد'), findsNothing);
    expect(find.text('شرب 2 لتر ماء يومياً'), findsOneWidget);

    // Navigate to Habits
    await tester.tap(find.text('العادات').last);
    await pumpUi(tester);
    expect(find.text('11,000 خطوة'), findsOneWidget);
    expect(find.textContaining('المستوى 2'), findsOneWidget);

    // Navigate to Reminders and filter
    await tester.tap(find.text('التذكيرات').last);
    await pumpUi(tester);
    expect(find.text('مراجعة التقرير'), findsOneWidget);
    await tester.tap(find.text('المنتهية (1)'));
    await pumpUi(tester);
    expect(find.text('اتصال سريع'), findsOneWidget);
    expect(find.text('مراجعة التقرير'), findsNothing);

    // Navigate to Settings and toggle dark theme
    await tester.tap(find.text('الإعدادات').last);
    await pumpUi(tester);
    expect(find.text('مظهر التطبيق'), findsOneWidget);
    await tester.tap(find.text('داكن'));
    await pumpUi(tester);
    expect(uiTheme, 'dark');
  });
}
