import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/models_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  Object? importResult;

  setUp(() {
    calls.clear();
    importResult = {'ok': false, 'error': 'الملف غير معروف'};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        calls.add(call.method);
        if (call.method == 'modelsState') {
          return {
            'usedMb': 10,
            'freeGb': 5,
            'activeCount': 0,
            'models': [
              {'key': 'ai:chat1', 'category': 'chat', 'label': 'نموذج محادثة', 'installed': true, 'mb': 400, 'license': 'MIT', 'desc': 'x', 'canSelect': true},
              {'key': 'tts:v1', 'category': 'chat', 'label': 'مجلد', 'installed': true, 'mb': 50, 'license': 'MIT', 'desc': 'y'},
            ],
          };
        }
        if (call.method == 'modelImport') return importResult;
        if (call.method == 'modelExport') return {'ok': true};
        return null;
      },
    );
  });

  testWidgets('models page: import shows server error, menu only on single-file models', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ModelsPage(onBack: () {})));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('استيراد نموذج من ملف'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    await t.tap(find.text('استيراد نموذج من ملف'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.contains('modelImport'), isTrue);
    expect(find.text('الملف غير معروف'), findsOneWidget);
    await t.tap(find.byIcon(Icons.more_vert_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ نسخة احتياطية'));
    await t.pump(const Duration(milliseconds: 300));
    expect(calls.contains('modelExport'), isTrue);
  });

  testWidgets('cancelled import shows nothing', (t) async {
    importResult = {'ok': false, 'cancelled': true};
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ModelsPage(onBack: () {})));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('استيراد نموذج من ملف'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(SnackBar), findsNothing);
  });
}
