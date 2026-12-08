import 'dart:async';

import 'package:flutter/material.dart';

import '../services/code_ai.dart';
import '../services/code_workspace.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';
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
  final DateTime at = DateTime.now();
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

  static const _ink = Color(0xFF0B4A38);

  /// Design scale, also limited by screen height so short screens do not overflow.
  double get _sc {
    final w = context.relayScale;
    final h = MediaQuery.sizeOf(context).height / 1000;
    return w < h ? w : h;
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  BoxDecoration _glass(double sc, double radius, {Color? color, Color? border}) => BoxDecoration(
    color: color ?? Colors.white.withValues(alpha: 0.92),
    borderRadius: BorderRadius.circular(radius * sc),
    border: Border.all(color: border ?? Colors.white, width: 2),
    boxShadow: [BoxShadow(color: const Color(0x1A1E5AA8), blurRadius: 18 * sc, offset: Offset(0, 6 * sc))],
  );

  Widget _foxAvatar(double d, {double ring = 4}) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      border: Border.all(color: const Color(0xFFDDEBF7), width: ring),
    ),
    padding: const EdgeInsets.all(3),
    child: ClipOval(
      child: Image.asset(
        'assets/images/design/fox_avatar_circle.png',
        fit: BoxFit.cover,
        errorBuilder: (c, e, s) => Container(
          color: const Color(0xFF1B8F5A),
          child: const Icon(Icons.pets_rounded, color: Colors.white),
        ),
      ),
    ),
  );

  Widget _userAvatar(double d) => Container(
    width: d,
    height: d,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF16A37A), Color(0xFF075C43)],
      ),
    ),
    child: Icon(Icons.person_rounded, color: Colors.white, size: d * 0.6),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sc = _sc;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [RelayDesign.skyTop, RelayDesign.skyMid, RelayDesign.skyBottom],
        ),
      ),
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Container(
              key: const Key('ai_header'),
              height: 124 * sc,
              margin: EdgeInsets.fromLTRB(26 * sc, 10 * sc, 26 * sc, 6 * sc),
              padding: EdgeInsets.symmetric(horizontal: 14 * sc),
              decoration: _glass(sc, 40),
              child: Row(
                children: [
                  Transform.translate(
                    offset: Offset(10 * sc, -6 * sc),
                    child: _foxAvatar(140 * sc, ring: 5),
                  ),
                  SizedBox(width: 20 * sc),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'موبايل كود',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(fontSize: 48 * sc, fontWeight: FontWeight.w900, color: _ink, height: 1.2),
                          ),
                          Text(
                            _cur.title.isEmpty ? 'مساعدك الذكي في البرمجة' : _cur.title,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(fontSize: 24 * sc, color: const Color(0xFF2B5C8A), height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.onBack != null) ...[
                    GestureDetector(
                      key: const Key('ai_back'),
                      onTap: widget.onBack,
                      child: Icon(Icons.chevron_left_rounded, size: 56 * sc, color: _ink),
                    ),
                    SizedBox(width: 8 * sc),
                  ],
                  GestureDetector(
                    key: const Key('ai_sessions_btn'),
                    onTap: () => setState(() => _showSessions = !_showSessions),
                    child: Container(
                      width: 80 * sc,
                      height: 80 * sc,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF5FA),
                        borderRadius: BorderRadius.circular(24 * sc),
                        border: Border.all(color: const Color(0xFFD5E3EE)),
                      ),
                      child: Icon(Icons.menu_rounded, size: 48 * sc, color: const Color(0xFF2B4C6E)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _brainBar(p),
          Expanded(child: _showSessions ? _sessionList(p) : _chat(p)),
          if (!_showSessions) _composer(p),
        ],
      ),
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
      cacheExtent: 5000,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      itemCount: l.length,
      itemBuilder: (c, i) => _bubble(p, l[i]),
    );
  }

  Widget _chatRow(bool user, Widget bubble) {
    final sc = _sc;
    final avatar = user ? _userAvatar(100 * sc) : _foxAvatar(104 * sc);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10 * sc),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        // RTL: first child is on the right. User: avatar far right. AI: avatar far left.
        mainAxisAlignment: user ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: user
            ? [avatar, SizedBox(width: 14 * sc), Flexible(child: bubble)]
            : [Flexible(child: bubble), SizedBox(width: 14 * sc), avatar],
      ),
    );
  }

  Widget _textBubble(_Item it, {required bool user}) {
    final sc = _sc;
    return Container(
      constraints: BoxConstraints(maxWidth: 520 * sc),
      padding: EdgeInsets.fromLTRB(26 * sc, 20 * sc, 26 * sc, 14 * sc),
      decoration: _glass(
        sc,
        34,
        color: user ? const Color(0xFFDDEEFB) : Colors.white.withValues(alpha: 0.95),
        border: user ? const Color(0xFFC9E2F5) : Colors.white,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            it.text.isEmpty ? '…' : it.text,
            style: TextStyle(fontSize: 28 * sc, height: 1.5, color: user ? const Color(0xFF1F3F66) : const Color(0xFF1B2A33)),
          ),
          SizedBox(height: 6 * sc),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_hhmm(it.at), style: TextStyle(fontSize: 22 * sc, color: const Color(0xFF7A8A99))),
              if (user) ...[
                SizedBox(width: 8 * sc),
                Icon(Icons.done_all_rounded, size: 26 * sc, color: const Color(0xFFF5B727)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _bubble(RelayPalette p, _Item it) {
    switch (it.kind) {
      case 'user':
        return _chatRow(true, _textBubble(it, user: true));
      case 'ai':
        return _chatRow(false, _textBubble(it, user: false));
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
    final sc = _sc;
    final diff = diffLines(it.before ?? '', it.content ?? '');
    final adds = diff.where((d) => d.kind == DiffKind.add).length;
    final dels = diff.where((d) => d.kind == DiffKind.del).length;
    return Container(
      key: Key('ai_edit_${it.path}'),
      margin: EdgeInsets.symmetric(vertical: 10 * sc),
      padding: EdgeInsets.all(22 * sc),
      decoration: _glass(sc, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 82 * sc,
                height: 82 * sc,
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F0FC),
                  borderRadius: BorderRadius.circular(24 * sc),
                ),
                child: Icon(Icons.code_rounded, color: const Color(0xFF2F7BEA), size: 50 * sc),
              ),
              SizedBox(width: 18 * sc),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    it.path!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 28 * sc, fontWeight: FontWeight.w800, color: const Color(0xFF1B2A33)),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 22 * sc, vertical: 12 * sc),
                decoration: BoxDecoration(
                  color: const Color(0xFFDDF6EA),
                  borderRadius: BorderRadius.circular(26 * sc),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '+$adds ', style: const TextStyle(color: Color(0xFF138A5E))),
                        TextSpan(text: '−$dels', style: const TextStyle(color: Color(0xFFD33F34))),
                      ],
                    ),
                    style: TextStyle(fontSize: 30 * sc, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 14 * sc),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              constraints: BoxConstraints(maxHeight: 200 * sc),
              decoration: BoxDecoration(
                color: const Color(0xFF1F2A36),
                borderRadius: BorderRadius.circular(18 * sc),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final d in diff)
                      Container(
                        color: d.kind == DiffKind.add
                            ? const Color(0xFF1F6B4A).withValues(alpha: 0.55)
                            : d.kind == DiffKind.del
                            ? const Color(0xFF8A2D2D).withValues(alpha: 0.55)
                            : null,
                        padding: EdgeInsets.symmetric(horizontal: 12 * sc),
                        child: Text(
                          '${d.kind == DiffKind.add
                              ? '+'
                              : d.kind == DiffKind.del
                              ? '-'
                              : ' '} ${d.text}',
                          style: TextStyle(
                            color: const Color(0xFFE6EDF3),
                            fontFamily: 'monospace',
                            fontSize: 21 * sc,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 16 * sc),
          if (it.state == 'pending')
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: GestureDetector(
                    key: Key('ai_apply_${it.path}'),
                    onTap: () => _apply(it),
                    child: Container(
                      height: 82 * sc,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(41 * sc),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF16A37A), Color(0xFF075C43)],
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('طبّق التغييرات',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(fontSize: 30 * sc, fontWeight: FontWeight.w800, color: Colors.white)),
                            SizedBox(width: 12 * sc),
                            Container(
                              width: 44 * sc,
                              height: 44 * sc,
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                              child: Icon(Icons.check_rounded, color: const Color(0xFF0E7C59), size: 32 * sc),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 14 * sc),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    key: Key('ai_reject_${it.path}'),
                    onTap: () => setState(() => it.state = 'rejected'),
                    child: Container(
                      height: 82 * sc,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(41 * sc),
                        border: Border.all(color: const Color(0xFF1FA77D), width: 2),
                      ),
                      child: Text('ارفض',
                          style: TextStyle(fontSize: 28 * sc, fontWeight: FontWeight.w800, color: _ink)),
                    ),
                  ),
                ),
              ],
            )
          else
            Text(
              it.state == 'applied' ? 'انطبق' : 'انرفض',
              style: TextStyle(color: const Color(0xFF5C6B7A), fontSize: 24 * sc),
            ),
        ],
      ),
    );
  }

  Widget _composer(RelayPalette p) {
    final sc = _sc;
    return SafeArea(
      top: false,
      child: Container(
        margin: EdgeInsets.fromLTRB(14 * sc, 6 * sc, 14 * sc, 8 * sc),
        padding: EdgeInsets.all(12 * sc),
        decoration: _glass(sc, 54),
        child: Row(
          children: [
            _busy
                ? GestureDetector(
                    key: const Key('ai_stop'),
                    onTap: _stop,
                    child: Container(
                      width: 90 * sc,
                      height: 90 * sc,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFC83E38)),
                      child: Icon(Icons.stop_rounded, color: Colors.white, size: 46 * sc),
                    ),
                  )
                : GestureDetector(
                    key: const Key('ai_send'),
                    onTap: _blocked ? null : _send,
                    child: Container(
                      width: 90 * sc,
                      height: 90 * sc,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _blocked
                            ? null
                            : const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFF16A37A), Color(0xFF075C43)],
                              ),
                        color: _blocked ? const Color(0xFFB8C4CC) : null,
                      ),
                      child: Icon(Icons.send_rounded, color: Colors.white, size: 42 * sc),
                    ),
                  ),
            SizedBox(width: 14 * sc),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 26 * sc),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1F5),
                  borderRadius: BorderRadius.circular(45 * sc),
                ),
                child: TextField(
                  key: const Key('ai_input'),
                  controller: _input,
                  enabled: !_blocked,
                  minLines: 1,
                  maxLines: 4,
                  style: TextStyle(fontSize: 28 * sc),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 26 * sc),
                    hintText: _plan ? 'اطلب خطة (قراءة فقط)' : 'اكتب رسالتك هنا...',
                    hintStyle: TextStyle(fontSize: 28 * sc, color: const Color(0xFF8A9AA8)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
