import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/levels_page.dart';
import 'package:instinct_relay/screens/pet_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:instinct_relay/widgets/fanak_mascot.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('levels page lists six levels and progress', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(LevelsPage(points: 300, onBack: () {})));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('المستويات'), findsOneWidget);
    for (final n in FanakProgression.levelNames) {
      expect(find.text(n), findsWidgets);
    }
    expect(find.textContaining('باقي 200 نقطة للمستوى 4'), findsOneWidget);
  });

  testWidgets('pet page wardrobe toggles and saves', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var levels = 0;
    await t.pumpWidget(host(PetPage(
      data: const {'points': 600},
      onBack: () {},
      onOpenLevels: () => levels++,
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('خزانة فنك'), findsOneWidget);
    expect(FanakOutfit.instance.isOn(2), isTrue);
    await t.tap(find.byType(Switch).first);
    await t.pump();
    expect(FanakOutfit.instance.isOn(2), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('fanak_outfit_off'), ['2']);
    await t.tap(find.text('المستويات والمكافآت'));
    expect(levels, 1);
    await FanakOutfit.instance.toggle(2);
  });
}
