import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/main.dart';
import 'package:instinct_relay/screens/habits_page.dart';
import 'package:instinct_relay/screens/home_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'compact shell keeps the prayer habit and nested juz navigation',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      GamePoints.shared.debugReset();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      var prayerState = 1;
      var scheduleOpens = 0;
      final writes = <Map<Object?, Object?>>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.instinct.relay/app'),
        (call) async {
          switch (call.method) {
            case 'authState':
              return {'signedIn': true, 'profileDone': true};
            case 'dashboard':
              return {
                'habits': {
                  'p': {'state': prayerState},
                },
                'serviceEnabled': true,
                'prayer': {
                  'city': 'غزة',
                  'names': [
                    'الفجر',
                    'الشروق',
                    'الظهر',
                    'العصر',
                    'المغرب',
                    'العشاء',
                  ],
                  'times': [
                    '05:17',
                    '06:31',
                    '11:39',
                    '14:28',
                    '16:45',
                    '18:04',
                  ],
                },
              };
            case 'setHabit':
              final args = call.arguments as Map<Object?, Object?>;
              writes.add(args);
              if (args['key'] == 'p') prayerState = args['state'] as int;
              return <String, dynamic>{};
            case 'openPrayer':
              scheduleOpens++;
              return null;
            default:
              return null;
          }
        },
      );
      for (final name in [
        'xyz.luan/audioplayers.global',
        'xyz.luan/audioplayers',
      ]) {
        messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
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
      messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers.global/events'),
        (_) async => null,
      );
      await t.pumpWidget(
        MaterialApp(
          theme: buildRelayTheme(Brightness.light),
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: RelayShell(
            themeMode: ThemeMode.light,
            onThemeChanged: (_) {},
            onToggleTheme: () {},
          ),
        ),
      );
      Future<void> pumpUi() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 500));
      }

      await pumpUi();
      await t.scrollUntilVisible(
        find.text('العبادات'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('العبادات'));
      await pumpUi();
      expect(find.text('سُجّلت اليوم'), findsOneWidget);
      expect(writes, isEmpty);
      await t.tap(find.text('عرض المواقيت'));
      expect(scheduleOpens, 1);
      await t.ensureVisible(find.text('تتبّع الصلاة'));
      await t.tap(find.text('تتبّع الصلاة'));
      await pumpUi();
      expect(find.text('الصلاة بوقتها'), findsOneWidget);
      await t.ensureVisible(
        find.descendant(
          of: find.byType(HabitsPage),
          matching: find.text('تمت'),
        ),
      );
      await t.tap(
        find.descendant(
          of: find.byType(HabitsPage),
          matching: find.text('تمت'),
        ),
      );
      await pumpUi();
      expect(writes, [
        {'key': 'p', 'state': 0},
      ]);
      await t.binding.handlePopRoute();
      await pumpUi();
      expect(find.text('سُجّلت اليوم'), findsNothing);
      await t.tap(find.text('المصحف'));
      await pumpUi();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await pumpUi();
      await t.tap(find.text('الأجزاء'));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await pumpUi();
      await t.tap(find.text('الجزء ٢'));
      await pumpUi();
      expect(find.text('الآيات ١٤٢ إلى ٢٥٢'), findsOneWidget);
      await t.tap(find.text('سُورَةُ البَقَرَةِ'));
      await pumpUi();
      final continuous = find.byKey(const Key('quran-continuous-text'));
      expect(continuous, findsOneWidget);
      final verse = find.descendant(
        of: continuous,
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'نهاية آية ١٤١',
        ),
      );
      expect(verse, findsOneWidget);
      expect(t.getCenter(verse).dy, inExclusiveRange(0, 640));
      for (final label in ['سور وآيات هذا الجزء', 'الأجزاء', 'العبادات']) {
        await t.binding.handlePopRoute();
        await pumpUi();
        expect(find.text(label), findsOneWidget);
      }
      await t.binding.handlePopRoute();
      await pumpUi();
      expect(find.byType(HomePage), findsOneWidget);
      expect(writes, [
        {'key': 'p', 'state': 0},
      ]);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await pumpUi();
    },
  );
}
