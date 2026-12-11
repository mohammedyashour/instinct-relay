import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/adhkar_page.dart';
import 'package:instinct_relay/services/adhkar_catalogue.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  testWidgets(
    'compact offline categories retain guidance and recitation roles',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      await t.runAsync(loadAdhkar);
      await t.pumpWidget(
        MaterialApp(
          theme: buildRelayTheme(Brightness.light),
          home: Scaffold(
            body: SafeArea(child: AdhkarPage(onBack: () {})),
          ),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await t.pumpAndSettle();
      Future<void> select(String label) async {
        await t.tap(find.byType(DropdownButtonFormField<DhikrScope>));
        await t.pumpAndSettle();
        final choice = find.text(label);
        final menu = find.byType(Scrollable).last;
        for (
          var i = 0;
          i < 16 && choice.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await t.drag(menu, const Offset(0, -170));
          await t.pumpAndSettle();
        }
        expect(choice.hitTestable(), findsOneWidget);
        await t.tap(choice.hitTestable());
        await t.pumpAndSettle();
      }

      await select('الحج والعمرة');
      final tally = find.text('٠ من ٣');
      await t.scrollUntilVisible(
        tally,
        175,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(tally);
      await t.pumpAndSettle();
      expect(find.text('التهليل؛ يدعو بين المرّات'), findsOneWidget);
      await t.tap(tally);
      await t.pumpAndSettle();
      expect(find.text('١ من ٣'), findsOneWidget);
      await select('الذكر والاستغفار');
      expect(find.textContaining('خبر عن عمله'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await t.scrollUntilVisible(
        find.text('حصن المسلم • ٢٥٨'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('حصن المسلم • ٢٥٨'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
