import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/mobile_code_page.dart';
import 'package:instinct_relay/services/code_workspace.dart';
import 'package:instinct_relay/theme/app_theme.dart';

void main() {
  test('cleanCodePath blocks traversal', () {
    expect(cleanCodePath('../x'), isNull);
    expect(cleanCodePath('/etc/passwd'), isNull);
    expect(cleanCodePath('a/../b'), isNull);
    expect(cleanCodePath(''), isNull);
    expect(cleanCodePath('lib//main.dart'), 'lib/main.dart');
  });

  testWidgets('open, edit, undo, save, find', (t) async {
    final store = MemoryCodeStore({'a.dart': 'int x = 1;\nint y = 2;'});
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: [RelayPalette.dark]),
      home: Scaffold(body: MobileCodePage(store: store)),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mc_file_a.dart')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('mc_editor')), 'int x = 5;\nint y = 2;');
    await t.pump();
    expect(find.textContaining('●'), findsOneWidget);
    await t.tap(find.byKey(const Key('mc_undo')));
    await t.pump();
    expect(find.textContaining('●'), findsNothing);
    await t.enterText(find.byKey(const Key('mc_editor')), 'int x = 7;');
    await t.pump();
    await t.tap(find.byKey(const Key('mc_save')));
    await t.pumpAndSettle();
    expect(await store.read('a.dart'), 'int x = 7;');
    await t.tap(find.byKey(const Key('mc_findbtn')));
    await t.pump();
    await t.enterText(find.byKey(const Key('mc_find')), 'int');
    await t.pump();
    expect(find.text('1'), findsWidgets);
  });
}
