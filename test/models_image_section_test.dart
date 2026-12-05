import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:instinct_relay/widgets/offline_image_models_section.dart';

Map<String, Object?> _m(String id, bool installed) => {
      'id': id, 'title': id, 'desc': 'd', 'license': 'OpenRAIL', 'licenseUrl': '', 'source': '',
      'sizeMb': 1900, 'installed': installed, 'downloading': false, 'progress': 0, 'note': '',
      'minRamMb': 3000, 'deviceRamMb': 8000, 'availRamMb': 5000, 'ramOk': true,
      'sizes': [512], 'defSize': 512, 'steps': [4], 'defSteps': 4,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (c) async {
        calls.add(c.method);
        if (c.method == 'imageOfflineModels') return [_m('lcm', true), _m('realvis', false)];
        if (c.method == 'imageOfflineDownload') return {'ok': true};
        return null;
      },
    );
  });

  testWidgets('lists image models; download needs licence; delete confirms', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      home: const Scaffold(body: SingleChildScrollView(child: OfflineImageModelsSection())),
    ));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('lcm'), findsOneWidget);
    expect(find.text('realvis'), findsOneWidget);
    await t.tap(find.byKey(const Key('img_download_realvis')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('رخصة النموذج'), findsOneWidget);
    expect(calls, isNot(contains('imageOfflineDownload')));
    await t.tap(find.text('أوافق ونزّل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls, contains('imageOfflineDownload'));
    await t.tap(find.byKey(const Key('img_delete_lcm')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('حذف النموذج'), findsOneWidget);
    expect(calls, isNot(contains('imageOfflineDelete')));
    await t.pumpWidget(const SizedBox());
  });
}
