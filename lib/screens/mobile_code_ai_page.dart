import 'dart:async';

import 'package:flutter/material.dart';

import '../services/code_ai.dart';
import '../services/code_workspace.dart';
import '../theme/app_theme.dart';
import '../widgets/code_agent_permissions_card.dart';
import '../widgets/ui_kit.dart';

const kMaxAgentSteps = 6;
const kMaxSnapshots = 50;

/// State before an AI edit; [before] null means the file did not exist.
class CodeSnapshot {
  const CodeSnapshot(this.path, this.before, this.after, this.at);
  final String path;
  final String? before;
  final String after;
  final DateTime at;
}

/// One item rendered in the chat list.
class _Item {
  _Item(
    this.kind, {
    this.text = '',
    this.path,
    this.content,
    this.before,
    this.req,
  });
  final String kind; // user | ai | edit | plan | tool
  String text;
  final String? path;
  final String? content;
  final String? before;
  final AiToolRequest? req;
  bool existed = true;
  String state = 'pending'; // pending | applied | rejected | allowed | denied
}

/// Phase 2 of "موبايل كود": AI chat with diff approval, plan mode, tool
/// permission cards and sessions. Backend is injected; no cloud unless the
/// user explicitly enabled it ([allowCloud]).
class MobileCodeAiPage extends StatefulWidget {
  const MobileCodeAiPage({
    super.key,
    required this.store,
    required this.backend,
    required this.sessions,
    this.onBack,
    this.allowCloud = false,
    this.autoApply = true,
    required this.permissions,
  });
  final CodeStore store;
  final CodeChatBackend backend;
  final CodeSessionStore sessions;
  final VoidCallback? onBack;
  final bool allowCloud;

  /// Agent mode default: edits are applied on their own, with a snapshot first.
  final bool autoApply;

  /// Capability toggles, shared with the settings screen.
  final CodeAgentPermissions permissions;

  @override
  State<MobileCodeAiPage> createState() => _MobileCodeAiPageState();
}

class _MobileCodeAiPageState extends State<MobileCodeAiPage> {
  late CodeSession _cur = widget.sessions.sessions.isNotEmpty
      ? widget.sessions.sessions.first
      : widget.sessions.create();
  final Map<String, List<_Item>> _items = {};
  final _input = TextEditingController();
  bool _plan = false;
  late bool _auto = widget.autoApply;
  final List<CodeSnapshot> _snaps = [];
  bool _busy = false;
  bool _showSessions = false;
  StreamSubscription<CodeAiEvent>? _sub;

  List<_Item> get _list => _items.putIfAbsent(
    _cur.id,
    () => [
      for (final m in _cur.messages)
        _Item(m.role == 'user' ? 'user' : 'ai', text: m.text),
    ],
  );

  bool get _blocked => widget.backend.isCloud && !widget.allowCloud;

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty || _busy || _blocked) return;
    _input.clear();
    _cur.messages.add(CodeAiMessage('user', t));
    if (_cur.messages.length == 1) {
      _cur.title = t.length > 24 ? '${t.substring(0, 24)}…' : t;
    }
    final list = _list;
    final cur = _cur;
    list.add(_Item('user', text: t));
    setState(() => _busy = true);
    var steps = 0;
    while (mounted && _busy) {
      final again = await _turn(cur, list);
      // Agent loop: continue only after tools ran on their own (auto mode).
      if (!again || ++steps >= kMaxAgentSteps) break;
    }
    if (mounted) setState(() => _busy = false);
  }

  /// One backend call. Returns true when a tool result should be fed back.
  Future<bool> _turn(CodeSession cur, List<_Item> list) async {
    final reply = _Item('ai');
    list.add(reply);
    var toolRan = false;
    final done = Completer<void>();
    _sub = widget.backend
        .send(List.of(cur.messages), plan: _plan)
        .listen(
          (e) async {
            switch (e) {
              case AiText():
                reply.text += e.delta;
              case AiEditProposal():
                final clean = cleanCodePath(e.path);
                if (clean == null || clean != e.path) {
                  list.add(
                    _Item(
                      'ai',
                      text: 'تجاهلت تعديلاً خارج مجلد المشروع: ${e.path}',
                    ),
                  );
                } else if (_plan) {
                  list.add(
                    _Item('plan', text: 'خطة: تعديل ${e.path}', path: e.path),
                  );
                } else if (!await _mayWrite(e.path, list)) {
                  // note already added
                } else {
                  final existed = (await widget.store.list()).contains(e.path);
                  var before = '';
                  if (existed) {
                    try {
                      before = await widget.store.read(e.path);
                    } catch (_) {}
                  }
                  final it = _Item(
                    'edit',
                    path: e.path,
                    content: e.newContent,
                    before: before,
                  )..existed = existed;
                  list.add(it);
                  if (_auto) await _apply(it);
                }
              case AiDeleteProposal():
                final clean = cleanCodePath(e.path);
                if (clean == null || clean != e.path) {
                  list.add(
                    _Item(
                      'ai',
                      text: 'تجاهلت حذفاً خارج مجلد المشروع: ${e.path}',
                    ),
                  );
                } else if (_plan) {
                  list.add(
                    _Item('plan', text: 'خطة: حذف ${e.path}', path: e.path),
                  );
                } else if (!widget.permissions.deleteFiles) {
                  list.add(
                    _Item('ai', text: 'منعت حذف ${e.path}: صلاحية الحذف مغلقة'),
                  );
                } else {
                  final files = await widget.store.list();
                  if (files.contains(e.path)) {
                    var before = '';
                    try {
                      before = await widget.store.read(e.path);
                    } catch (_) {}
                    list.add(_Item('del', path: e.path, before: before));
                  }
                }
              case AiToolRequest():
                if (!kAllowedCodeTools.contains(e.tool) ||
                    !widget.permissions.readFiles) {
                  list.add(_Item('tool', req: e)..state = 'denied');
                } else {
                  final it = _Item('tool', req: e);
                  list.add(it);
                  if (_auto) {
                    await _allow(it);
                    toolRan = true;
                  }
                }
              case AiError():
                list.add(_Item('ai', text: 'خطأ: ${e.message}'));
              case AiSaveSuggestion():
                list.add(
                  _Item(
                    'ai',
                    text: 'كود بدون صيغة ملف: استخدم صفحة الوكيل لحفظه',
                  ),
                );
              case AiProgress():
                break;
              case AiUnreadable():
                list.add(_Item('ai', text: e.raw));
              case AiDone():
                break;
            }
            if (mounted) setState(() {});
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
          onError: (_) {
            list.add(_Item('ai', text: 'خطأ في الاتصال بالنموذج'));
            if (!done.isCompleted) done.complete();
          },
        );
    await done.future;
    if (reply.text.isNotEmpty)
      cur.messages.add(CodeAiMessage('assistant', reply.text));
    if (reply.text.isEmpty) list.remove(reply);
    return toolRan;
  }

  void _stop() {
    _sub?.cancel();
    setState(() => _busy = false);
  }

  Future<void> _apply(_Item it) async {
    try {
      await widget.store.write(it.path!, it.content!);
      _snaps.add(
        CodeSnapshot(
          it.path!,
          it.existed ? it.before : null,
          it.content!,
          DateTime.now(),
        ),
      );
      if (_snaps.length > kMaxSnapshots) _snaps.removeAt(0);
      if (mounted) setState(() => it.state = 'applied');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('تعذّر كتابة الملف')));
    }
  }

  /// Checks create/edit permission. Adds a note item when blocked.
  Future<bool> _mayWrite(String path, List<_Item> list) async {
    final existed = (await widget.store.list()).contains(path);
    final ok = existed
        ? widget.permissions.editFiles
        : widget.permissions.createFiles;
    if (!ok) {
      list.add(
        _Item(
          'ai',
          text: 'منعت ${existed ? 'تعديل' : 'إنشاء'} $path: الصلاحية مغلقة',
        ),
      );
    }
    return ok;
  }

  Future<void> _applyDelete(_Item it) async {
    try {
      await widget.store.delete(it.path!);
      _snaps.add(CodeSnapshot(it.path!, it.before, '', DateTime.now()));
      if (_snaps.length > kMaxSnapshots) _snaps.removeAt(0);
      if (mounted) setState(() => it.state = 'applied');
    } catch (_) {}
  }

  void _openPermissions() {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CodeAgentPermissionsCard(permissions: widget.permissions),
        ),
      ),
    );
  }

  Future<void> _undoLast() async {
    if (_snaps.isEmpty) return;
    final sn = _snaps.last;
    String? now;
    try {
      now = await widget.store.read(sn.path);
    } catch (_) {}
    if (now != null && now != sn.after && mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('الملف تغيّر بعد تعديل الذكاء'),
          content: Text('التراجع بيمسح تعديلاتك اللاحقة على ${sn.path}. تكمل؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('تراجع'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (sn.before == null) {
      await widget.store.delete(sn.path);
    } else {
      await widget.store.write(sn.path, sn.before!);
    }
    _snaps.removeLast();
    if (mounted) setState(() {});
  }

  Future<void> _allow(_Item it) async {
    final r = it.req!;
    String out;
    try {
      if (r.tool == 'read_file') {
        out = await widget.store.read(r.args['path'] ?? '');
      } else {
        out = (await widget.store.list()).join('\n');
      }
      it.state = 'allowed';
    } catch (_) {
      out = 'تعذّر التنفيذ';
      it.state = 'denied';
    }
    _cur.messages.add(CodeAiMessage('tool', '${r.tool}: $out'));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'موبايل كود · الذكاء',
          subtitle: _cur.title,
          leading: RoundBackButton(onTap: widget.onBack ?? () {}),
          trailing: IconButton(
            key: const Key('ai_sessions_btn'),
            onPressed: () => setState(() => _showSessions = !_showSessions),
            icon: Icon(Icons.history_rounded, color: p.muted),
          ),
        ),
        _brainBar(p),
        Expanded(child: _showSessions ? _sessionList(p) : _chat(p)),
        if (!_showSessions) _composer(p),
      ],
    );
  }

  Widget _brainBar(RelayPalette p) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Row(
      children: [
        Icon(
          widget.backend.isCloud ? Icons.cloud_outlined : Icons.memory_rounded,
          color: p.emerald,
          size: 18,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _blocked
                ? 'هذا النموذج سحابي وما فعّلته. اختر نموذجاً منزَّلاً.'
                : '${widget.backend.label} · ${widget.backend.isCloud ? 'يحتاج إنترنت' : 'على الجهاز'}',
            key: const Key('ai_brain'),
            style: TextStyle(
              color: _blocked ? p.danger : p.muted,
              fontSize: 12,
            ),
          ),
        ),
        FilterChip(
          key: const Key('ai_auto'),
          label: Text(_auto ? 'تلقائي' : 'اسألني'),
          selected: _auto,
          onSelected: (v) => setState(() => _auto = v),
        ),
        IconButton(
          key: const Key('ai_perms'),
          tooltip: 'الصلاحيات',
          onPressed: _openPermissions,
          icon: Icon(Icons.shield_outlined, color: p.muted),
        ),
        if (_snaps.isNotEmpty)
          IconButton(
            key: const Key('ai_undo'),
            tooltip: 'تراجع عن آخر تعديل',
            onPressed: _undoLast,
            icon: Icon(Icons.undo_rounded, color: p.emerald),
          ),
        FilterChip(
          key: const Key('ai_plan'),
          label: const Text('وضع الخطة'),
          selected: _plan,
          onSelected: (v) => setState(() => _plan = v),
        ),
      ],
    ),
  );

  Widget _sessionList(RelayPalette p) {
    final ss = widget.sessions.sessions;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        FilledButton.icon(
          key: const Key('ai_new_session'),
          onPressed: () => setState(() {
            _cur = widget.sessions.create();
            _showSessions = false;
          }),
          icon: const Icon(Icons.add_rounded),
          label: const Text('جلسة جديدة'),
        ),
        const SizedBox(height: 8),
        for (final s in ss)
          SurfaceCard(
            key: Key('ai_session_${s.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            borderColor: s.id == _cur.id ? p.emerald : null,
            onTap: () => setState(() {
              _cur = s;
              _showSessions = false;
            }),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${s.title} · ${s.messages.length} رسالة',
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  key: Key('ai_del_${s.id}'),
                  icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                  onPressed: () => setState(() {
                    widget.sessions.delete(s.id);
                    _items.remove(s.id);
                    if (s.id == _cur.id) {
                      _cur = ss.isNotEmpty
                          ? ss.first
                          : widget.sessions.create();
                    }
                  }),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _chat(RelayPalette p) {
    final l = _list;
    if (l.isEmpty) {
      return Center(
        child: Text(
          'اسأل عن الكود أو اطلب تعديلاً. كل تعديل ينعرض لك قبل ما ينكتب.',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      itemCount: l.length,
      itemBuilder: (c, i) => _bubble(p, l[i]),
    );
  }

  Widget _bubble(RelayPalette p, _Item it) {
    switch (it.kind) {
      case 'user':
        return Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.mintSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(it.text, style: TextStyle(color: p.ink)),
          ),
        );
      case 'ai':
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
            ),
            child: Text(
              it.text.isEmpty ? '…' : it.text,
              style: TextStyle(color: p.ink),
            ),
          ),
        );
      case 'plan':
        return SurfaceCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Icon(Icons.checklist_rounded, color: p.amber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${it.text} (وضع الخطة: ما انطبق شي)',
                  style: TextStyle(color: p.ink),
                ),
              ),
            ],
          ),
        );
      case 'tool':
        return _toolCard(p, it);
      case 'del':
        return _delCard(p, it);
      default:
        return _editCard(p, it);
    }
  }

  Widget _delCard(RelayPalette p, _Item it) {
    return SurfaceCard(
      key: Key('ai_del_${it.path}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.delete_outline_rounded, color: p.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'حذف ${it.path}',
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (it.state == 'pending')
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('ai_delok_${it.path}'),
                    style: FilledButton.styleFrom(backgroundColor: p.danger),
                    onPressed: () => _applyDelete(it),
                    child: const Text('أكّد الحذف'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('ai_delno_${it.path}'),
                  onPressed: () => setState(() => it.state = 'rejected'),
                  child: const Text('ارفض'),
                ),
              ],
            )
          else
            Text(
              it.state == 'applied' ? 'انحذف (فيه تراجع)' : 'انرفض',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _toolCard(RelayPalette p, _Item it) {
    final r = it.req!;
    final args = r.args.entries.map((e) => '${e.key}=${e.value}').join(' ');
    final label = switch (it.state) {
      'allowed' => 'سُمح',
      'denied' =>
        kAllowedCodeTools.contains(r.tool)
            ? 'مرفوض'
            : 'مرفوض تلقائياً (غير مدعوم بعد)',
      _ => '',
    };
    return SurfaceCard(
      key: Key('ai_tool_${r.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.build_circle_outlined, color: p.amber),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${r.tool} $args',
                    style: TextStyle(
                      color: p.ink,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (it.state == 'pending')
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('ai_allow_${r.id}'),
                    onPressed: () => _allow(it),
                    child: const Text('اسمح مرة وحدة'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('ai_deny_${r.id}'),
                  onPressed: () => setState(() => it.state = 'denied'),
                  child: const Text('ارفض'),
                ),
              ],
            )
          else
            Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _editCard(RelayPalette p, _Item it) {
    final diff = diffLines(it.before ?? '', it.content ?? '');
    final adds = diff.where((d) => d.kind == DiffKind.add).length;
    final dels = diff.where((d) => d.kind == DiffKind.del).length;
    return SurfaceCard(
      key: Key('ai_edit_${it.path}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.difference_outlined, color: p.emerald),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    it.path!,
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              Text(
                '+$adds -$dels',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: p.isDark
                    ? const Color(0xFF0B1512)
                    : const Color(0xFFF4F8F6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final d in diff)
                      Container(
                        color: d.kind == DiffKind.add
                            ? p.emerald.withValues(alpha: 0.18)
                            : d.kind == DiffKind.del
                            ? p.danger.withValues(alpha: 0.18)
                            : null,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '${d.kind == DiffKind.add
                              ? '+'
                              : d.kind == DiffKind.del
                              ? '-'
                              : ' '} ${d.text}',
                          style: TextStyle(
                            color: p.ink,
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (it.state == 'pending')
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('ai_apply_${it.path}'),
                    onPressed: () => _apply(it),
                    child: const Text('طبّق'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('ai_reject_${it.path}'),
                  onPressed: () => setState(() => it.state = 'rejected'),
                  child: const Text('ارفض'),
                ),
              ],
            )
          else
            Text(
              it.state == 'applied' ? 'انطبق' : 'انرفض',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _composer(RelayPalette p) => Container(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
    decoration: BoxDecoration(
      color: p.surface,
      border: Border(top: BorderSide(color: p.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('ai_input'),
            controller: _input,
            enabled: !_blocked,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              isDense: true,
              hintText: _plan ? 'اطلب خطة (قراءة فقط)' : 'اكتب طلبك',
            ),
          ),
        ),
        const SizedBox(width: 8),
        _busy
            ? IconButton(
                key: const Key('ai_stop'),
                onPressed: _stop,
                icon: Icon(Icons.stop_circle_outlined, color: p.danger),
              )
            : IconButton(
                key: const Key('ai_send'),
                onPressed: _blocked ? null : _send,
                icon: Icon(Icons.send_rounded, color: p.emerald),
              ),
      ],
    ),
  );
}
