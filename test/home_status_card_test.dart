import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/home_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Future<String?> _pump(WidgetTester t, String link, Map<String, dynamic> data,
    List<String> opened) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('com.instinct.relay/app'),
          (call) async {
    if (call.method == 'linkState') return link;
    if (call.method == 'toggleService') throw StateError('must not toggle');
    return null;
  });
  t.view.physicalSize = const Size(820, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: buildRelayTheme(Brightness.dark),
    home: Scaffold(
      body: HomePage(
        data: data,
        loading: false,
        onOpen: opened.add,
        onChanged: () {},
        themeMode: ThemeMode.dark,
        onToggleTheme: () {},
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 200));
  return null;
}

void main() {
  testWidgets('not linked', (t) async {
    await _pump(t, 'none', {'serviceEnabled': true}, []);
    expect(find.text('غير مربوط'), findsOneWidget);
  });
  testWidgets('linked, running, no command', (t) async {
    await _pump(t, 'linked', {'serviceEnabled': true}, []);
    expect(find.text('متصل، بانتظار أوامر'), findsOneWidget);
  });
  testWidgets('linked, running, with command', (t) async {
    await _pump(t, 'linked', {'serviceEnabled': true, 'lastCommand': 'x'}, []);
    expect(find.text('متصل'), findsOneWidget);
  });
  testWidgets('linked, service stopped', (t) async {
    await _pump(t, 'linked', {'serviceEnabled': false}, []);
    expect(find.text('مربوط، الخدمة متوقفة'), findsOneWidget);
  });
  testWidgets('tap opens log and never toggles', (t) async {
    final opened = <String>[];
    await _pump(t, 'linked', {'serviceEnabled': true}, opened);
    await t.tap(find.text('اتصال إنستينكت'));
    await t.pump();
    expect(opened, contains('log'));
  });
}
