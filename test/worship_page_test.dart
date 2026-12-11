import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/worship_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

const fixture = <String, dynamic>{
  'habits': {
    'p': {'state': 1},
  },
  'prayer': {
    'city': 'غزة',
    'names': ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'],
    'times': ['05:17', '06:31', '11:39', '14:28', '16:45', '18:04'],
  },
};
void main() {
  testWidgets(
    'shows existing aggregate status and links to all four sections',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final opened = <String>[];
      var openedTimes = false;
      var back = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildRelayTheme(Brightness.light),
          home: Scaffold(
            body: WorshipPage(
              data: fixture,
              onOpen: opened.add,
              onBack: () => back = true,
              onPrayerTimes: () => openedTimes = true,
            ),
          ),
        ),
      );
      expect(find.text('سُجّلت اليوم'), findsOneWidget);
      expect(find.text('16:45'), findsOneWidget);
      expect(find.text('الشروق'), findsNothing);
      await tester.tap(find.text('عرض المواقيت'));
      for (final label in ['المصحف', 'الأذكار', 'المسبحة', 'تتبّع الصلاة']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
      }
      await tester.tap(find.byTooltip('رجوع'));
      expect(opened, ['quran', 'adhkar', 'tasbih', 'habits']);
      expect(openedTimes, isTrue);
      expect(back, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
