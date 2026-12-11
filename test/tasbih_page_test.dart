import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/tasbih_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'counts, undoes, sets targets, confirms reset and restores offline',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const storage = 'relay_tasbih_v1';
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildRelayTheme(Brightness.light),
            home: Scaffold(body: TasbihPage(onBack: () {})),
          ),
        );
        await tester.pumpAndSettle();
      }

      final dial = find.bySemanticsLabel('زد العدّاد');
      await open();
      expect(dial.hitTestable(), findsOneWidget);
      final dialSize = tester.getSize(dial);
      expect(dialSize.width, greaterThanOrEqualTo(120));
      expect(dialSize.height, greaterThanOrEqualTo(120));
      expect(
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('سبحان الله').first,
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .dy,
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('الحمد لله').first,
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .dy,
      );
      expect(
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('الله أكبر').first,
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .dy,
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('أستغفر الله').first,
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .dy,
      );
      await tester.tap(find.byTooltip('إيقاف الاهتزاز'));
      await tester.tap(dial);
      await tester.tap(dial);
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(storage), [
        '0',
        '33',
        '0',
        '2',
        '0',
        '0',
        '0',
      ]);
      await tester.tap(find.text('الحمد لله').first);
      await tester.pumpAndSettle();
      await tester.tap(dial);
      final goal = find.text('٩٩');
      await tester.ensureVisible(goal);
      await tester.tap(goal);
      await tester.pumpAndSettle();
      expect(prefs.getStringList(storage), [
        '1',
        '99',
        '0',
        '2',
        '1',
        '0',
        '0',
      ]);
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(find.text('من ٩٩'), findsOneWidget);
      final reset = find.text('تصفير');
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList(storage)![4], '1');
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'تصفير'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList(storage)![4], '0');
      final phrase = find.text('سبحان الله').first;
      await tester.ensureVisible(phrase);
      await tester.tap(phrase);
      await tester.pumpAndSettle();
      final undo = find.text('تراجع');
      await tester.ensureVisible(undo);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(prefs.getStringList(storage)![3], '1');
      expect(tester.takeException(), isNull);
    },
  );
}
