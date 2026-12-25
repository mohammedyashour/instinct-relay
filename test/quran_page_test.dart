import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instinct_relay/screens/quran_page.dart';
import 'package:instinct_relay/services/quran_bookmark.dart';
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
    final scale = ValueNotifier(1.0);
    addTearDown(scale.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRelayTheme(Brightness.light),
        builder: (context, child) => ValueListenableBuilder<double>(
          valueListenable: scale,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(value)),
            child: child!,
          ),
        ),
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
    expect(find.byType(ListTile), findsNWidgets(2));
    await tester.tap(find.byType(ListTile).last);
    await tester.pumpAndSettle();
    scale.value = 2;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('انتقل إلى آية').hitTestable(), findsOneWidget);
    expect(find.text('قراءة متصلة').hitTestable(), findsOneWidget);
    scale.value = 1;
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
    expect(find.text('كمّل من آخر مكان'), findsOneWidget);
    await QuranResume(2, 142, reciter: 'mahmoud-husary').save();
    // Re-open the index as on an app restart, without altering the older explicit mark.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRelayTheme(Brightness.light),
        home: Scaffold(
          body: SafeArea(child: QuranPage(onBack: () {})),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 320)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('استماع'), findsOneWidget);
    expect(find.textContaining('آية ١٤٢'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quran-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quran-continuous-text')), findsOneWidget);
    expect(find.text('محمود خليل الحصري'), findsOneWidget);
    expect((await QuranBookmark.read())?.surah, 112);
    final flowViewport = find.byKey(const PageStorageKey('quran-flow'));
    final verse = find.descendant(
      of: flowViewport,
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'نهاية آية ١٤١',
      ),
    );
    expect(tester.getCenter(verse).dy, inExclusiveRange(0, 852));
    await tester.fling(flowViewport, const Offset(0, -950), 1800);
    await tester.pumpAndSettle();
    final moved = await QuranResume.read();
    expect(moved?.reciter, isNull);
    expect(moved?.ayah, greaterThan(142));
    await tester.tap(find.byTooltip('فهرس السور'));
    await tester.pumpAndSettle();
    expect(find.textContaining('قراءة ·'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
