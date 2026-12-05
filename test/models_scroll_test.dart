import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/models_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        if (call.method == 'modelsState') {
          return {
            'usedMb': 10,
            'freeGb': 5,
            'activeCount': 0,
            'models': [
              for (var i = 0; i < 6; i++)
                {
                  'key': 'ai:m$i',
                  'category': 'chat',
                  'label': 'نموذج رقم $i',
                  'installed': true,
                  'mb': 400,
                  'license': 'MIT',
                  'desc': 'وصف',
                  'canSelect': true,
                },
            ],
          };
        }
        return null;
      },
    );
  });

  testWidgets('whole models page scrolls as one: header scrolls away with the list', (t) async {
    t.view.physicalSize = const Size(900, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: ModelsPage(onBack: () {}))),
    ));
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text('النماذج والذكاء المحلي', skipOffstage: false), findsOneWidget);
    expect(find.text('نموذج رقم 5'), findsNothing);

    await t.fling(find.byType(CustomScrollView), const Offset(0, -600), 3000);
    await t.pump(const Duration(milliseconds: 500));

    expect(t.getTopLeft(find.text('النماذج والذكاء المحلي', skipOffstage: false)).dy,
        lessThan(0.0));
    expect(find.text('نموذج رقم 5'), findsOneWidget);
  });
}
