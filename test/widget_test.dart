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
  late String chosenLlm;
  late bool modelDownloading;

  Future<void> pumpUi(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  setUp(() {
    serviceEnabled = true;
    points = 160;
    uiTheme = 'system';
    chosenLlm = 'llm05';
    modelDownloading = false;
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
                'steps': 5963,
                'stepMeters': 4174,
                'stepKcal': 188,
                'uiTheme': uiTheme,
                'installedModelsCount': 1,
                'phoenixRunning': false,
                'accountLinked': false,
                'accountEmail': '',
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
            case 'modelsState':
              return {
                'usedMb': 429.0,
                'freeGb': 22.4,
                'online': true,
                'chosenLlm': chosenLlm,
                'chosenVoice': 'nabra',
                'activeCount': modelDownloading ? 1 : 0,
                'models': [
                  {
                    'key': 'ai:llm05',
                    'id': 'llm05',
                    'category': 'chat',
                    'label': 'Qwen2.5 0.5B',
                    'desc': 'نموذج محادثة سريع',
                    'license': 'Apache-2.0',
                    'mb': 429,
                    'installed': true,
                    'selected': chosenLlm == 'llm05',
                    'canSelect': true,
                    'active': false,
                    'paused': false,
                    'progress': 0,
                    'gotMb': 0,
                    'phase': '',
                    'note': '',
                  },
                  {
                    'key': 'ai:llm15',
                    'id': 'llm15',
                    'category': 'chat',
                    'label': 'Qwen2.5 1.5B',
                    'desc': 'نموذج محادثة أقوى',
                    'license': 'Apache-2.0',
                    'mb': 1066,
                    'installed': false,
                    'selected': false,
                    'canSelect': true,
                    'active': modelDownloading,
                    'paused': false,
                    'progress': modelDownloading ? 35 : 0,
                    'gotMb': modelDownloading ? 373 : 0,
                    'phase': 'dl',
                    'note': '',
                  },
                ],
              };
            case 'modelAction':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              if (args['action'] == 'download') modelDownloading = true;
              if (args['action'] == 'pause') modelDownloading = false;
              return 'ok';
            case 'phoenixState':
              return {
                'running': false,
                'state': 'idle',
                'user': '',
                'answer': '',
                'level': 0.0,
                'pendingAction': false,
                'status': 'جاهز للاستماع',
                'orusOn': true,
                'autoListen': false,
                'showText': true,
                'offlineMode': false,
                'autoOffline': true,
                'bargeIn': true,
                'defaultModel': 'gemini-3.5-flash',
              };
            case 'phoenixAskText':
              return {'ok': true, 'answer': 'أهلاً بك، أنا فينكس!', 'offline': false};
            case 'authState':
              return {
                'firebaseReady': true,
                'googleReady': true,
                'signedIn': false,
                'email': '',
                'emailVerified': false,
                'linked': false,
                'bound': false,
                'baked': false,
                'pairingEnabled': true,
              };
            case 'authSignInEmail':
              return {
                'firebaseReady': true,
                'googleReady': true,
                'signedIn': true,
                'email': 'user@example.com',
                'emailVerified': true,
                'linked': false,
                'bound': true,
                'ok': true,
                'needsVerify': false,
                'message': 'تم تسجيل الدخول وربط الحساب بنجاح.',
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

  testWidgets('Home dashboard, Settings, Models, Phoenix Siri, and Auth work end-to-end', (
    tester,
  ) async {
    await tester.pumpWidget(const InstinctRelayApp());
    await pumpUi(tester);

    expect(find.text('كل يومك'), findsOneWidget);
    expect(find.text('بمكان واحد'), findsOneWidget);
    expect(find.textContaining('مواقيت الصلاة · غزة'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('5963 خطوة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('5963 خطوة'), findsOneWidget);

    // Open Phoenix Siri screen from Home shortcut
    await tester.scrollUntilVisible(
      find.text('اسأل فينكس'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('اسأل فينكس'));
    await pumpUi(tester);
    await tester.tap(find.text('اسأل فينكس'));
    await pumpUi(tester);
    expect(find.text('فينكس'), findsOneWidget);
    expect(find.text('جاهز لمحادثتك'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);

    // Navigate to Settings -> Models
    await tester.tap(find.text('الإعدادات').last);
    await pumpUi(tester);
    expect(find.text('النماذج والذكاء المحلي'), findsOneWidget);
    await tester.tap(find.text('النماذج والذكاء المحلي'));
    await pumpUi(tester);
    expect(find.text('Qwen2.5 0.5B'), findsOneWidget);
    await tester.ensureVisible(find.text('تنزيل (1066 MB)'));
    await pumpUi(tester);
    await tester.tap(find.text('تنزيل (1066 MB)'));
    await pumpUi(tester);
    expect(modelDownloading, isTrue);
    expect(find.textContaining('جاري التنزيل (35%)'), findsOneWidget);

    // Back to Settings -> Auth login page
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);
    await tester.tap(find.text('تسجيل الدخول وحسابي'));
    await pumpUi(tester);
    expect(find.text('الدخول بحساب Google'), findsOneWidget);
    expect(find.text('إنشاء الحساب'), findsNothing);
    await tester.tap(find.text('حساب جديد'));
    await pumpUi(tester);
    expect(find.text('إنشاء الحساب'), findsOneWidget);

    // Back to Settings and toggle dark theme
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);
    await tester.tap(find.text('داكن'));
    await pumpUi(tester);
    expect(uiTheme, 'dark');
  });
}
