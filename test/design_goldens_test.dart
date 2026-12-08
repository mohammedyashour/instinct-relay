import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/account_page.dart';
import 'package:instinct_relay/screens/chat_page.dart';
import 'package:instinct_relay/screens/games/xo_page.dart';
import 'package:instinct_relay/screens/levels_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/screens/phoenix_siri_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'golden_support.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.instinct.relay/app'),
            (call) async {
      switch (call.method) {
        case 'dashboard':
          return {'creditsLimit': 20, 'creditsLeft': 17, 'creditsOptIn': true};
        case 'phoenixState':
          return {'state': 'idle', 'gemKey': ''};
        case 'authState':
          return {'linked': true, 'signedIn': true, 'email': 'user@example.com'};
        case 'getProfile':
          return {'name': 'محمد', 'country': 'PS'};
        case 'linkState':
          return 'linked';
        case 'getMirror':
          return false;
        case 'collection':
          return [];
      }
      return null;
    });
  });

  Future<void> shoot(WidgetTester t, Widget w, String name) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await loadCairo();
    await t.pumpWidget(_host(w));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    await settleImages(t);
    await expectLater(find.byType(Scaffold).first,
        matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('account page', (t) async {
    await shoot(
        t,
        AccountPage(
          onBack: () {},
          onOpenAuth: (_) {},
          onChanged: () {},
          onOpenProfile: () {},
          onOpenPair: () {},
          onOpenLog: () {},
          onOpenBackup: () {},
          onOpenLevels: () {},
          fennecLevel: 3,
          fennecPoints: 420,
        ),
        'account_page');
  });

  testWidgets('chat page', (t) async {
    await shoot(
        t, ChatPage(onChanged: () {}, onOpenPhoenix: () {}), 'chat_page');
  });

  testWidgets('phoenix page', (t) async {
    await shoot(t, PhoenixSiriPage(onBack: () {}), 'phoenix_page');
  });

  testWidgets('levels page', (t) async {
    await shoot(t, LevelsPage(points: 300, onBack: () {}), 'levels_page');
  });

  testWidgets('xo page', (t) async {
    final points = GamePoints();
    await points.load();
    await shoot(t, XoPage(points: points), 'xo_page');
  });
}
