import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/models_page.dart';
import 'package:instinct_relay/screens/phoenix_siri_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <Map<String, Object?>>[];
  var ramOk = true;
  var offline = false;
  Map<String, Object?> model(String id, {bool installed = false}) => {
        'key': 'ai:$id', 'category': 'chat', 'label': id, 'desc': 'وصف قصير', 'license': 'Apache-2.0',
        'licenseUrl': 'https://example.com/l', 'needsAccept': id != 'tiny', 'minRamMb': 9000,
        'deviceRamMb': 6000, 'availRamMb': 3000, 'ramOk': ramOk, 'installed': installed, 'mb': 4000,
        'canSelect': installed, 'selected': false,
      };
  setUp(() {
    calls.clear();
    ramOk = true;
    offline = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (c) async {
        switch (c.method) {
          case 'modelsState':
            return {'models': [model('qwen3_4b'), model('hermes3_3b', installed: true)], 'chosenLlm': 'ai:hermes3_3b', 'usedMb': 0, 'freeGb': 5, 'activeCount': 0};
          case 'modelAction':
            calls.add(Map<String, Object?>.from(c.arguments as Map));
            return 'ok';
          case 'phoenixSaveConfig':
            offline = (c.arguments as Map)['offlineMode'] == true;
            calls.add({'save': offline});
            return null;
          case 'phoenixState':
            return {'state': 'idle', 'offlineMode': offline};
          case 'dashboard':
            return {'creditsOptIn': true};
        }
        return null;
      },
    );
  });

  Future<void> pumpModels(WidgetTester t) async {
    t.view.physicalSize = const Size(900, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      home: Scaffold(body: ModelsPage(onBack: () {})),
    ));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('licence dialog then accepted download', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await pumpModels(t);
    await t.tap(find.textContaining('تنزيل (4000 MB)'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('رخصة النموذج'), findsOneWidget);
    expect(calls, isEmpty);
    await t.tap(find.text('أوافق ونزّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.single['accepted'], true);
    expect(calls.single['action'], 'download');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('RAM warning is soft: continue anyway still downloads', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    ramOk = false;
    await pumpModels(t);
    await t.tap(find.textContaining('تنزيل (4000 MB)'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('أوافق ونزّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الذاكرة قد لا تكفي'), findsWidgets);
    await t.tap(find.text('كمّل رغم ذلك'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.single['accepted'], true);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('RAM warning cancel blocks nothing but this download', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    ramOk = false;
    await pumpModels(t);
    await t.tap(find.textContaining('تنزيل (4000 MB)'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('أوافق ونزّل'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('إلغاء').last);
    await t.pump(const Duration(milliseconds: 300));
    expect(calls, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Phoenix brain row sets offlineMode and picks model', (t) async {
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
      home: Scaffold(body: PhoenixSiriPage(onBack: () {})),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byIcon(Icons.tune_rounded));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('brainRow')), findsOneWidget);
    await t.ensureVisible(find.text('نموذج أوفلاين'));
    await t.pump();
    await t.tap(find.text('نموذج أوفلاين'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.any((c) => c['save'] == true), isTrue);
    expect(find.textContaining('Moonshine'), findsOneWidget);
    expect(find.textContaining('hermes3_3b'), findsWidgets);
    await t.ensureVisible(find.byKey(const Key('pickOfflineModel')));
    await t.pump();
    await t.tap(find.byKey(const Key('pickOfflineModel')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('hermes3_3b').last);
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.any((c) => c['action'] == 'select' && c['key'] == 'ai:hermes3_3b'), isTrue);
    await t.pumpWidget(const SizedBox());
  });
}
