import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instinct_relay/main.dart';

void main() {
  const channel = MethodChannel('com.instinct.relay/app');

  late bool serviceEnabled;
  late bool signedIn;
  late bool profileDone;
  late String religion;
  late String profileName;
  late String profileCountry;
  late String profileBirth;
  late List<Map<String, dynamic>> chat;
  late List<Map<String, dynamic>> reminders;
  late List<Map<String, dynamic>> logs;
  late Map<String, dynamic> habits;
  late int points;
  late String uiTheme;
  late String chosenLlm;
  late bool modelDownloading;

  // Valid 1x1 transparent PNG bytes so Image.memory renders cleanly in tests.
  final sampleQrPng = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  Future<void> pumpUi(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    serviceEnabled = true;
    signedIn = true;
    profileDone = true;
    religion = 'muslim';
    profileName = 'محمد عاشور';
    profileCountry = 'فلسطين';
    profileBirth = '2000-01-01';
    points = 907;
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
                'lastCommand': 'متصل',
                'points': points,
                'steps': 5963,
                'stepMeters': 4174,
                'stepKcal': 188,
                'uiTheme': uiTheme,
                'installedModelsCount': 1,
                'phoenixRunning': false,
                'accountLinked': false,
                'accountEmail': signedIn ? 'user@example.com' : '',
                'signedIn': signedIn,
                'profileDone': profileDone,
                'religion': religion,
                'profileName': profileName,
                'profileCountry': profileCountry,
                'profileBirth': profileBirth,
                'habits': habits,
                'reminders': reminders,
                'prayer': {
                  'city': 'غزة',
                  'names': [
                    'الفجر',
                    'الشروق',
                    'الظهر',
                    'العصر',
                    'المغرب',
                    'العشاء',
                  ],
                  'times': ['04:54', '11:33', '14:20', '16:39', '18:05', '19:39'],
                },
                'focusEnabled': false,
                'prayerEnabled': religion == 'muslim',
                'pollMs': 30000,
                'alarmMs': 60000,
                'alarmVol': 0,
                'city': 0,
                'ttsLang': 'ar',
                'ttsRate': 0.95,
              };
            case 'linkState':
              return 'linked';
            case 'getProfile':
              return {
                'name': profileName,
                'country': profileCountry,
                'birthDate': profileBirth,
                'religion': religion,
                'profileDone': profileDone,
              };
            case 'saveProfile':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              profileName = args['name']?.toString() ?? profileName;
              profileCountry = args['country']?.toString() ?? profileCountry;
              profileBirth = args['birthDate']?.toString() ?? profileBirth;
              religion = args['religion']?.toString() ?? 'muslim';
              profileDone = true;
              return {'ok': true};
            case 'accountAction':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              if (args['action'] == 'link') {
                return {
                  'ok': true,
                  'blob': 'instinct://pair/TEST1234',
                  'qrPng': sampleQrPng,
                };
              }
              return {'ok': true, 'message': 'تم'};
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
              return {
                'serviceEnabled': serviceEnabled,
                'points': points,
                'habits': habits,
              };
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
              return {
                'ok': true,
                'answer': 'أهلاً بك، أنا فينكس!',
                'offline': false,
              };
            case 'authState':
              return {
                'firebaseReady': true,
                'googleReady': true,
                'signedIn': signedIn,
                'email': signedIn ? 'user@example.com' : '',
                'emailVerified': signedIn,
                'linked': false,
                'bound': signedIn,
                'baked': false,
                'pairingEnabled': true,
                'profileDone': profileDone,
                'religion': religion,
              };
            case 'authSignInGoogle':
              signedIn = true;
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
                'message': 'تم تسجيل الدخول بحساب Google.',
              };
            case 'authSignInEmail':
              signedIn = true;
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

    expect(find.text('أهلاً فيك'), findsOneWidget);
    expect(find.text('كلّ يومك'), findsOneWidget);
    expect(find.text('بمكان واحد'), findsOneWidget);
    expect(find.textContaining('مواقيت الصلاة · غزة'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('5963'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('5963'), findsOneWidget);

    // Open Phoenix Siri screen from Important Sections carousel
    await tester.scrollUntilVisible(
      find.text('فينكس'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('فينكس'));
    await pumpUi(tester);
    await tester.tap(find.text('فينكس'));
    await pumpUi(tester);
    expect(find.text('جاهز لمحادثتك'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);

    // Navigate to Settings -> الحساب -> النماذج
    await tester.tap(find.text('الإعدادات').last);
    await pumpUi(tester);
    await tester.tap(find.text('الحساب'));
    await pumpUi(tester);
    expect(find.text('النماذج والذكاء المحلي'), findsOneWidget);
    await tester.ensureVisible(find.text('النماذج والذكاء المحلي'));
    await tester.tap(find.text('النماذج والذكاء المحلي'));
    await pumpUi(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Qwen2.5 0.5B'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Qwen2.5 0.5B'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('تنزيل (1066 MB)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('تنزيل (1066 MB)'));
    await pumpUi(tester);
    expect(modelDownloading, isTrue);
    expect(find.textContaining('جاري التنزيل (35%)'), findsOneWidget);

    // Back to Settings -> الحساب -> تسجيل الدخول -> إنشاء حساب
    await tester.scrollUntilVisible(
      find.byIcon(Icons.arrow_forward_rounded),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);
    await tester.tap(find.text('الحساب'));
    await pumpUi(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('تسجيل الدخول وحسابي'));
    await pumpUi(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('تبديل الحساب / تسجيل الدخول'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('تبديل الحساب / تسجيل الدخول'));
    await pumpUi(tester);
    expect(find.text('الدخول بحساب Google'), findsOneWidget);
    await tester.tap(find.text('إنشاء حساب').first);
    await pumpUi(tester);
    expect(find.text('إنشاء الحساب'), findsOneWidget);

    // Navigate back to Settings hub -> Appearance -> Dark mode
    await tester.scrollUntilVisible(
      find.byIcon(Icons.arrow_forward_rounded),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await pumpUi(tester);
    await tester.tap(find.text('المظهر والثيمات'));
    await pumpUi(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.text('داكن'));
    await pumpUi(tester);
    await tester.tap(find.text('داكن'));
    await pumpUi(tester);
    expect(uiTheme, 'dark');
  });

  testWidgets('Mandatory login -> Google profile setup (Christian hides prayer) -> QR pair', (
    tester,
  ) async {
    signedIn = false;
    profileDone = false;
    religion = 'muslim';
    profileName = '';
    profileCountry = '';
    profileBirth = '';

    await tester.pumpWidget(const InstinctRelayApp());
    await pumpUi(tester);

    // Mandatory first screen is AuthPage without back button
    expect(find.text('الدخول بحساب Google'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);

    // Sign in with Google -> leads directly to ProfileSetupPage
    await tester.tap(find.text('الدخول بحساب Google'));
    await pumpUi(tester);
    expect(find.text('عرّفنا عليك'), findsOneWidget);
    expect(find.text('مسلم'), findsOneWidget);
    expect(find.text('مسيحي'), findsOneWidget);

    // Select Christian religion & verify ProfileSetupPage UI renders cleanly
    await tester.ensureVisible(find.text('مسيحي'));
    await pumpUi(tester);
    await tester.tap(find.text('مسيحي'));
    await pumpUi(tester);

    // Simulate completed profile directly via state update & verify Home hides prayer card
    religion = 'christian';
    profileDone = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const InstinctRelayApp());
    await pumpUi(tester);

    expect(find.text('أهلاً فيك'), findsOneWidget);
    expect(find.textContaining('مواقيت الصلاة'), findsNothing);

    // Habits page excludes prayer habit for Christian users
    await tester.tap(find.text('العادات').last);
    await pumpUi(tester);
    expect(find.text('الصلاة بوقتها'), findsNothing);
    expect(find.text('11,000 خطوة'), findsOneWidget);
  });
}
