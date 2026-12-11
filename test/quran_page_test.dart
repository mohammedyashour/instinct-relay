import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instinct_relay/screens/quran_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('opens the surah reader from the offline index', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
      'xyz.luan/audioplayers',
      'com.instinct.relay/app',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (call.method == 'create') {
          final id = (call.arguments as Map)['playerId'];
          messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null,
          );
        }
        return null;
      });
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final font = FontLoader('AmiriQuran')
      ..addFont(rootBundle.load('assets/fonts/AmiriQuran-Regular.ttf'));
    await tester.runAsync(font.load);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRelayTheme(Brightness.light),
        home: Scaffold(
          body: SafeArea(child: QuranPage(onBack: () {})),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.text('المصحف'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '١١٢');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    final flow = tester.widget<Text>(
      find.byKey(const Key('quran-continuous-text')),
    );
    expect(flow.textSpan!.toPlainText(), contains('قُلْ هُوَ'));
    expect(find.text('آية ١'), findsNothing);
    expect(find.byKey(const Key('quran-opening')), findsOneWidget);
    await tester.tap(find.text('آية بآية'));
    await tester.pumpAndSettle();
    expect(find.text('آية ١'), findsOneWidget);
    expect(find.textContaining('قُلْ هُوَ'), findsOneWidget);
    await tester.tap(find.text('قراءة متصلة'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quran-continuous-text')), findsOneWidget);
    expect(find.text('آية ١'), findsNothing);
    expect(find.text('—:—'), findsOneWidget);
    await tester.tap(find.byTooltip('أضف للمفضلة'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('إزالة من المفضلة'), findsOneWidget);
    await tester.tap(find.byTooltip('خيارات التلاوة'));
    await tester.pumpAndSettle();
    expect(find.text('تنزيل السورة'), findsOneWidget);
    expect(find.byKey(const Key('quran-continuous-text')), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.byTooltip('طي أدوات التلاوة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('احفظ موضع القراءة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('فهرس السور'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quran-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quran-continuous-text')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
