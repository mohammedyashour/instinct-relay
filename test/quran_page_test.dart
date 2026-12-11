import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/quran_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets('opens the surah reader from the offline index', (tester) async {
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
    await tester.tap(find.text('آية آية'));
    await tester.pumpAndSettle();
    expect(find.text('آية ١'), findsOneWidget);
    expect(find.textContaining('قُلْ هُوَ'), findsOneWidget);
    await tester.tap(find.text('قراءة متصلة'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quran-continuous-text')), findsOneWidget);
    expect(find.text('آية ١'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
