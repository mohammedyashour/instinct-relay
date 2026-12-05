import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/mobile_code_agent_page.dart';
import 'package:instinct_relay/services/code_agent.dart';
import 'package:instinct_relay/services/code_ai.dart';
import 'package:instinct_relay/services/code_workspace.dart';
import 'package:instinct_relay/theme/app_theme.dart';

CodeAgentRunner mk(
  MemoryCodeStore s,
  List<List<CodeAiEvent>> script, {
  bool auto = true,
  CodeAgentPermissions? perms,
  int max = 6,
}) => CodeAgentRunner(
  store: s,
  backend: FakeCodeChatBackend(script),
  permissions: perms ?? CodeAgentPermissions(),
  autoApply: auto,
  maxSteps: max,
);

class SlowBackend implements CodeChatBackend {
  @override
  String get label => 's';
  @override
  bool get isCloud => false;
  @override
  Stream<CodeAiEvent> send(List<CodeAiMessage> h, {required bool plan}) async* {
    yield const AiToolRequest('1', 'list_files', {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  test(
    'auto: reads, creates and edits several files, summary + undo all',
    () async {
      final s = MemoryCodeStore({'a.dart': 'old'});
      final r = mk(s, [
        [
          const AiToolRequest('1', 'read_file', {'path': 'a.dart'}),
        ],
        [
          const AiEditProposal('a.dart', 'new'),
          const AiEditProposal('b/c.html', '<p>'),
          const AiText('تم'),
        ],
      ]);
      await r.send('اعمل');
      expect(await s.read('a.dart'), 'new');
      expect(await s.read('b/c.html'), '<p>');
      expect(r.runs.single.changes.keys.toSet(), {'a.dart', 'b/c.html'});
      expect(r.activities.any((a) => a.kind == ActKind.read), isTrue);
      expect(await r.undoAll(r.runs.single), isEmpty);
      expect(await s.read('a.dart'), 'old');
      expect((await s.list()).contains('b/c.html'), isFalse);
    },
  );

  test('undo conflict when user edited later; force works', () async {
    final s = MemoryCodeStore({'a.dart': 'old'});
    final r = mk(s, [
      [const AiEditProposal('a.dart', 'ai')],
    ]);
    await r.send('x');
    await s.write('a.dart', 'mine');
    expect(await r.undoFile(r.runs.single, 'a.dart'), UndoResult.conflict);
    expect(await s.read('a.dart'), 'mine');
    expect(
      await r.undoFile(r.runs.single, 'a.dart', force: true),
      UndoResult.ok,
    );
    expect(await s.read('a.dart'), 'old');
  });

  test('ask mode waits; plan and bad paths never write', () async {
    final s = MemoryCodeStore({'a.dart': 'old'});
    final r = mk(s, [
      [
        const AiEditProposal('a.dart', 'new'),
        const AiEditProposal('../x', 'y'),
      ],
    ], auto: false);
    await r.send('x');
    expect(await s.read('a.dart'), 'old');
    final pend = r.activities.firstWhere((a) => a.state == ActState.pending);
    await r.applyEdit(pend);
    expect(await s.read('a.dart'), 'new');
    expect(r.activities.any((a) => a.kind == ActKind.blocked), isTrue);
    final s2 = MemoryCodeStore({'a.dart': 'old'});
    final r2 = mk(s2, [
      [const AiEditProposal('a.dart', 'new')],
    ]);
    r2.plan = true;
    await r2.send('x');
    expect(await s2.read('a.dart'), 'old');
  });

  test('delete needs permission and confirm even in auto', () async {
    final s = MemoryCodeStore({'a.dart': 'zz'});
    final perms = CodeAgentPermissions();
    final r = mk(s, [
      [const AiDeleteProposal('a.dart')],
      [const AiDeleteProposal('a.dart')],
    ], perms: perms);
    await r.send('1');
    expect(await s.read('a.dart'), 'zz');
    perms.set(delete: true);
    await r.send('2');
    expect(await s.read('a.dart'), 'zz');
    await r.confirmDelete(
      r.activities.lastWhere((a) => a.kind == ActKind.delete),
    );
    expect(await s.list(), isEmpty);
    expect(await r.undoAll(r.runs.last), isEmpty);
    expect(await s.read('a.dart'), 'zz');
  });

  test('edit permission off blocks; read off tells the model', () async {
    final s = MemoryCodeStore({'a.dart': 'old'});
    final perms = CodeAgentPermissions(editFiles: false, readFiles: false);
    final r = mk(s, [
      [
        const AiEditProposal('a.dart', 'new'),
        const AiToolRequest('1', 'read_file', {'path': 'a.dart'}),
      ],
      [const AiText('ok')],
    ], perms: perms);
    await r.send('x');
    expect(await s.read('a.dart'), 'old');
    expect(
      r.messages.any((m) => m.role == 'tool' && m.text.startsWith('Denied')),
      isTrue,
    );
  });

  test('step limit stops endless tool loops', () async {
    final s = MemoryCodeStore({'a': '1'});
    final r = mk(s, [
      [const AiToolRequest('1', 'list_files', {})],
    ], max: 3);
    await r.send('x');
    expect(r.step, 3);
    expect(r.busy, isFalse);
  });

  test('stop ends the run', () async {
    final r = CodeAgentRunner(
      store: MemoryCodeStore(),
      backend: SlowBackend(),
      permissions: CodeAgentPermissions(),
    );
    final f = r.send('x');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    r.stop();
    await f;
    expect(r.busy, isFalse);
    expect(r.step, lessThan(6));
  });

  test('cloud backend blocked', () async {
    final r = CodeAgentRunner(
      store: MemoryCodeStore(),
      backend: FakeCodeChatBackend([
        [const AiText('x')],
      ], isCloud: true),
      permissions: CodeAgentPermissions(),
    );
    await r.send('x');
    expect((r.backend as FakeCodeChatBackend).calls, 0);
  });

  testWidgets(
    'page: empty project welcome, example creates file, summary and undo',
    (t) async {
      final projects = MemoryCodeProjects();
      final be = FakeCodeChatBackend([
        [
          const AiEditProposal('index.html', '<h1>hi</h1>'),
          const AiText('أنشأت الصفحة'),
        ],
      ]);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [RelayPalette.dark]),
          home: Scaffold(
            body: MobileCodeAgentPage(
              projects: projects,
              backend: be,
              permissions: CodeAgentPermissions(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('مشروعك فاضي وجاهز'), findsOneWidget);
      await t.tap(find.byKey(const Key('ag_ex_0')));
      await t.pumpAndSettle();
      final store = await projects.open('my_project');
      expect(await store.read('index.html'), '<h1>hi</h1>');
      expect(find.textContaining('الملفات المتغيرة (1)'), findsOneWidget);
      await t.tap(find.byKey(const Key('ag_undo_index.html')));
      await t.pumpAndSettle();
      expect(await store.list(), isEmpty);
    },
  );

  testWidgets('page: new project and switching keeps separate stores', (
    t,
  ) async {
    final projects = MemoryCodeProjects();
    final be = FakeCodeChatBackend([
      [const AiEditProposal('a.txt', 'x')],
    ]);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: Scaffold(
          body: MobileCodeAgentPage(
            projects: projects,
            backend: be,
            permissions: CodeAgentPermissions(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ag_projects')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ag_new_project')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'second');
    await t.tap(find.text('إنشاء'));
    await t.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    expect(find.text('مشروعك فاضي وجاهز'), findsOneWidget);
    expect(await projects.list(), containsAll(['my_project', 'second']));
  });

  test('project mode: plan first, then one file per turn', () async {
    final s = MemoryCodeStore();
    final be = FakeCodeChatBackend([
      [const AiText('- index.html: page\n- style.css: styles')],
      [const AiEditProposal('index.html', '<h1>x</h1>')],
      [const AiEditProposal('style.css', 'h1{}')],
    ]);
    final r = CodeAgentRunner(
      store: s,
      backend: be,
      permissions: CodeAgentPermissions(),
    );
    await r.send('اعمل موقع بسيط');
    expect(be.calls, 3);
    expect(await s.list(), ['index.html', 'style.css']);
    expect(r.filePlan.map((e) => e.status), ['done', 'done']);
  });

  test(
    'project mode: model skips a file -> marked failed, next continues',
    () async {
      final s = MemoryCodeStore();
      final be = FakeCodeChatBackend([
        [const AiText('- a.html\n- b.css')],
        [const AiText('sorry')],
        [const AiEditProposal('b.css', 'x{}')],
      ]);
      final r = CodeAgentRunner(
        store: s,
        backend: be,
        permissions: CodeAgentPermissions(),
      );
      await r.send('make a website');
      expect(r.filePlan.map((e) => e.status), ['failed', 'done']);
      expect(await s.list(), ['b.css']);
    },
  );

  test(
    'project mode: no file list -> clear message, nothing written',
    () async {
      final s = MemoryCodeStore();
      final r = mk(s, [
        [const AiText('hello')],
      ]);
      await r.send('make a website');
      expect(r.activities.any((a) => a.kind == ActKind.blocked), isTrue);
      expect(await s.list(), isEmpty);
    },
  );

  test(
    'suggestion is never auto-saved; save uses chosen name + undo',
    () async {
      final s = MemoryCodeStore();
      final r = mk(s, [
        [const AiSaveSuggestion('index.html', '<p>', false)],
      ]);
      await r.send('add a button');
      expect(await s.list(), isEmpty);
      final a = r.activities.firstWhere((a) => a.kind == ActKind.suggest);
      expect(await r.saveSuggestion(a, '../x'), isFalse);
      expect(await r.saveSuggestion(a, 'page.html'), isTrue);
      expect(await s.read('page.html'), '<p>');
      expect(await r.undoAll(r.runs.single), isEmpty);
      expect(await s.list(), isEmpty);
    },
  );

  test('suggestion respects create permission', () async {
    final s = MemoryCodeStore();
    final r = mk(s, [
      [const AiSaveSuggestion('a.html', 'x', false)],
    ], perms: CodeAgentPermissions(createFiles: false));
    await r.send('add a button');
    final a = r.activities.firstWhere((a) => a.kind == ActKind.suggest);
    expect(await r.saveSuggestion(a, 'a.html'), isFalse);
    expect(await s.list(), isEmpty);
  });

  testWidgets('page: small model warning and suggestion card', (t) async {
    final be = FakeCodeChatBackend([
      [const AiSaveSuggestion('index.html', '<p>x</p>', true)],
    ], label: 'Gemma 1B');
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: Scaffold(
          body: MobileCodeAgentPage(
            projects: MemoryCodeProjects(),
            backend: be,
            permissions: CodeAgentPermissions(),
            modelParamsB: 1.0,
            onOpenModels: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ag_small_warn')), findsOneWidget);
    expect(find.byKey(const Key('ag_open_models')), findsOneWidget);
    await t.enterText(find.byKey(const Key('ag_input')), 'add a button');
    await t.tap(find.byKey(const Key('ag_send')));
    await t.pumpAndSettle();
    expect(find.textContaining('ممكن يكون ناقصاً'), findsOneWidget);
    await t.tap(find.textContaining('احفظ كملف').last);
    await t.pumpAndSettle();
    expect(find.text('انحفظ كملف'), findsOneWidget);
  });

  test('project names are validated', () {
    expect(validProjectName('my-app_1'), isTrue);
    expect(validProjectName('../x'), isFalse);
    expect(validProjectName('a/b'), isFalse);
    expect(validProjectName(''), isFalse);
  });
}
