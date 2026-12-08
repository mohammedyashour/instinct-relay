import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/mobile_code_ai_page.dart';
import 'package:instinct_relay/services/code_ai.dart';
import 'package:instinct_relay/services/code_workspace.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget w) => MaterialApp(
  theme: ThemeData(extensions: [RelayPalette.dark]),
  home: Scaffold(body: w),
);

Future<void> say(WidgetTester t, String s) async {
  await t.enterText(find.byKey(const Key('ai_input')), s);
  await t.tap(find.byKey(const Key('ai_send')));
  await t.pumpAndSettle();
}

void main() {
  permTests();
  test('diffLines', () {
    final d = diffLines('a\nb\nc', 'a\nx\nc');
    expect(d.where((e) => e.kind == DiffKind.add).map((e) => e.text), ['x']);
    expect(d.where((e) => e.kind == DiffKind.del).map((e) => e.text), ['b']);
  });

  testWidgets('edit not written until apply', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final store = MemoryCodeStore({'a.dart': 'old'});
    final be = FakeCodeChatBackend([
      [
        const AiText('تمام'),
        const AiEditProposal('a.dart', 'new'),
        const AiDone(),
      ],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: store,
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
          autoApply: false,
        ),
      ),
    );
    await say(t, 'عدّل');
    expect(await store.read('a.dart'), 'old');
    await t.ensureVisible(find.byKey(const Key('ai_apply_a.dart')));
    await t.tap(find.byKey(const Key('ai_apply_a.dart')));
    await t.pumpAndSettle();
    expect(await store.read('a.dart'), 'new');
  });

  testWidgets('reject leaves file; plan mode never applies', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final store = MemoryCodeStore({'a.dart': 'old'});
    final be = FakeCodeChatBackend([
      [const AiEditProposal('a.dart', 'new')],
      [const AiEditProposal('a.dart', 'plan')],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: store,
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
          autoApply: false,
        ),
      ),
    );
    await say(t, 'x');
    await t.ensureVisible(find.byKey(const Key('ai_reject_a.dart')));
    await t.tap(find.byKey(const Key('ai_reject_a.dart')));
    await t.pump();
    expect(await store.read('a.dart'), 'old');
    await t.tap(find.byKey(const Key('ai_plan')));
    await t.pump();
    await say(t, 'y');
    expect(find.byKey(const Key('ai_apply_a.dart')), findsNothing);
    expect(find.textContaining('وضع الخطة: ما انطبق', skipOffstage: false), findsOneWidget);
  });

  testWidgets('tools: run auto-denied, read needs permission', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final store = MemoryCodeStore({'a.dart': 'hi'});
    final be = FakeCodeChatBackend([
      [
        const AiToolRequest('1', 'run', {'cmd': 'ls'}),
        const AiToolRequest('2', 'read_file', {'path': 'a.dart'}),
      ],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: store,
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
          autoApply: false,
        ),
      ),
    );
    await say(t, 'x');
    expect(find.byKey(const Key('ai_allow_1')), findsNothing);
    expect(find.textContaining('مرفوض تلقائياً'), findsOneWidget);
    expect(find.byKey(const Key('ai_allow_2')), findsOneWidget);
    await t.tap(find.byKey(const Key('ai_allow_2')));
    await t.pump();
    expect(find.text('سُمح'), findsOneWidget);
  });

  testWidgets('cloud backend blocked unless allowed', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final be = FakeCodeChatBackend([
      [const AiText('x')],
    ], isCloud: true);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: MemoryCodeStore(),
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
        ),
      ),
    );
    expect(find.textContaining('سحابي وما فعّلته'), findsOneWidget);
    await t.tap(find.byKey(const Key('ai_send')));
    await t.pump();
    expect(be.calls, 0);
  });

  testWidgets('sessions: new and delete', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final ss = CodeSessionStore();
    final be = FakeCodeChatBackend([
      [const AiText('r')],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: MemoryCodeStore(),
          backend: be,
          sessions: ss,
          permissions: CodeAgentPermissions(),
        ),
      ),
    );
    await say(t, 'hello');
    await t.tap(find.byKey(const Key('ai_sessions_btn')));
    await t.pump();
    await t.tap(find.byKey(const Key('ai_new_session')));
    await t.pump();
    expect(ss.sessions.length, 2);
    await t.tap(find.byKey(const Key('ai_sessions_btn')));
    await t.pump();
    await t.tap(find.byKey(const Key('ai_del_s1')));
    await t.pump();
    expect(ss.sessions.length, 1);
  });

  testWidgets('agent mode: auto-apply multi files, snapshot, undo, loop', (
    t,
  ) async {
    final store = MemoryCodeStore({'a.dart': 'old'});
    final be = FakeCodeChatBackend([
      [
        const AiToolRequest('1', 'read_file', {'path': 'a.dart'}),
      ],
      [
        const AiEditProposal('a.dart', 'new'),
        const AiEditProposal('b/c.dart', 'fresh'),
        const AiEditProposal('../evil', 'x'),
        const AiToolRequest('9', 'run', {'cmd': 'x'}),
      ],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: store,
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
        ),
      ),
    );
    await say(t, 'اشتغل');
    expect(be.calls, 2);
    expect(await store.read('a.dart'), 'new');
    expect(await store.read('b/c.dart'), 'fresh');
    expect((await store.list()).contains('../evil'), isFalse);
    expect(find.textContaining('خارج مجلد المشروع'), findsOneWidget);
    await t.tap(find.byKey(const Key('ai_undo')));
    await t.pumpAndSettle();
    expect((await store.list()).contains('b/c.dart'), isFalse);
    await t.tap(find.byKey(const Key('ai_undo')));
    await t.pumpAndSettle();
    expect(await store.read('a.dart'), 'old');
  });

  testWidgets('auto mode never applies in plan mode', (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final store = MemoryCodeStore({'a.dart': 'old'});
    final be = FakeCodeChatBackend([
      [const AiEditProposal('a.dart', 'new')],
    ]);
    await t.pumpWidget(
      host(
        MobileCodeAiPage(
          store: store,
          backend: be,
          sessions: CodeSessionStore(),
          permissions: CodeAgentPermissions(),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('ai_plan')));
    await t.pump();
    await say(t, 'x');
    expect(await store.read('a.dart'), 'old');
  });
}

void permTests() {
  testWidgets(
    'permissions: edit off blocks, delete off by default, delete confirm + undo',
    (t) async {
    t.view.physicalSize = const Size(804, 1744);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
      final store = MemoryCodeStore({'a.dart': 'old', 'z.dart': 'zz'});
      final perms = CodeAgentPermissions();
      final be = FakeCodeChatBackend([
        [const AiDeleteProposal('z.dart')],
        [const AiEditProposal('a.dart', 'new')],
        [const AiDeleteProposal('z.dart')],
      ]);
      await t.pumpWidget(
        host(
          MobileCodeAiPage(
            store: store,
            backend: be,
            sessions: CodeSessionStore(),
            permissions: perms,
          ),
        ),
      );
      await say(t, '1');
      expect(await store.read('z.dart'), 'zz');
      expect(find.textContaining('صلاحية الحذف مغلقة'), findsOneWidget);
      perms.set(edit: false);
      await say(t, '2');
      expect(await store.read('a.dart'), 'old');
      perms.set(delete: true);
      await say(t, '3');
      expect(await store.read('z.dart'), 'zz');
      await t.tap(find.byKey(const Key('ai_delok_z.dart')));
      await t.pumpAndSettle();
      expect((await store.list()).contains('z.dart'), isFalse);
      await t.tap(find.byKey(const Key('ai_undo')));
      await t.pumpAndSettle();
      expect(await store.read('z.dart'), 'zz');
    },
  );
}
