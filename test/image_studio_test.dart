import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/image_studio_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Map<String, Object?> _m(String id, {bool installed = false, bool dl = false, int prog = 0, bool ramOk = true}) => {
      'id': id, 'title': id.toUpperCase(), 'desc': 'd', 'license': 'OpenRAIL', 'licenseUrl': 'https://x',
      'source': 's', 'sizeMb': 1900, 'installed': installed, 'downloading': dl, 'progress': prog, 'note': '',
      'minRamMb': 3000, 'deviceRamMb': 8000, 'availRamMb': ramOk ? 5000 : 1000, 'ramOk': ramOk,
      'sizes': [512, 768], 'defSize': 512, 'steps': [2, 4, 8], 'defSteps': 4,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  var state = 'idle';
  var ramOk = true;
  setUp(() {
    calls.clear();
    state = 'idle';
    ramOk = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (c) async {
        calls.add(c.method);
        switch (c.method) {
          case 'imageOfflineModels':
            return [_m('lcm', installed: true, ramOk: ramOk), _m('sdxl_int8', dl: true, prog: 40), _m('realvis')];
          case 'imageOfflineStatus':
            return {'state': state, 'phase': 'denoise', 'step': 2, 'steps': 4, 'path': '/nope.png', 'elapsedMs': 3000, 'msPerStep': 900, 'rssMb': 2100, 'peakRssMb': 2300, 'availRamMb': 2000, 'log': 'line1'};
          case 'imageOfflineStart':
            state = 'running';
            return {'ok': true};
          case 'imageOfflineDownload':
            return {'ok': true};
        }
        return null;
      },
    );
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(820, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.dark),
      home: Scaffold(body: ImageStudioPage(onBack: () {}, pollMs: 100000)),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('shows real sizes and generate starts offline engine only', (t) async {
    await pump(t);
    expect(find.textContaining('1900 MB'), findsWidgets);
    await t.enterText(find.byKey(const Key('studioPrompt')), 'a cat');
    await t.tap(find.byKey(const Key('studioGenerate')));
    await t.pump(const Duration(milliseconds: 200));
    expect(calls, contains('imageOfflineStart'));
    expect(calls.any((c) => c == 'generateImage'), isFalse);
    expect(find.byKey(const Key('studioCancel')), findsOneWidget);
    expect(find.byKey(const Key('studioCopyLog')), findsOneWidget);
    state = 'idle';
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('download asks for licence first', (t) async {
    await pump(t);
    await t.scrollUntilVisible(find.byKey(const Key('download_realvis')), 100, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('download_realvis')));
    await t.tap(find.byKey(const Key('download_realvis')), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('رخصة النموذج'), findsOneWidget);
    expect(calls, isNot(contains('imageOfflineDownload')));
    await t.tap(find.text('أوافق ونزّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls, contains('imageOfflineDownload'));
  });

  testWidgets('RAM warning when ramOk is false', (t) async {
    ramOk = false;
    await pump(t);
    expect(find.byKey(const Key('studioRamWarning')), findsOneWidget);
  });
}
