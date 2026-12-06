import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/home_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home renders and opens pet from the hero', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final opened = <String>[];
    // Unified wallet: home shows level/balance from the wallet, not data.
    SharedPreferences.setMockInitialValues({
      'games_points_total_v1': 300,
      'games_points_lifetime_v1': 300,
    });
    GamePoints.shared.debugReset();
    await GamePoints.shared.load();
    await t.pumpWidget(MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(
        body: HomePage(
          data: const {
            'points': 300,
            'steps': 5963,
            'stepMeters': 4174,
            'stepKcal': 188,
            'serviceEnabled': true,
            'prayer': {
              'city': 'غزة',
              'names': ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'],
              'times': ['04:52', '06:20', '11:32', '14:20', '16:39', '18:02'],
            },
          },
          loading: false,
          onOpen: opened.add,
          onChanged: () {},
          themeMode: ThemeMode.light,
          onToggleTheme: () {},
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    // The test font (Ahem) is much wider than the real Arabic font, so
    // overflow reports here are expected and not a layout verdict.
    t.takeException();
    await t.tap(find.textContaining('المستوى 3').first);
    expect(opened, ['pet']);
  });
}
