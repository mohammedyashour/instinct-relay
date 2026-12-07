import 'package:flutter/material.dart';

import '../services/agent_model_pick.dart';
import '../services/code_agent.dart';
import '../services/code_ai.dart';
import '../services/code_reply_parser.dart';
import '../services/code_workspace.dart';
import '../theme/app_theme.dart';
import '../widgets/code_agent_permissions_card.dart';
import '../widgets/ui_kit.dart';
import 'mobile_code_page.dart';

const kCodeExamples = <String>[
  'أنشئ صفحة HTML بسيطة فيها عنوان وزر',
  'أنشئ برنامج Python يطبع جدول الضرب',
  'اشرح لي ملفات المشروع',
];

/// Mobile Code main screen: the agent chat. Files and editor open from it.
class MobileCodeAgentPage extends StatefulWidget {
  const MobileCodeAgentPage({
    super.key,
    required this.projects,
    required this.backend,
    required this.permissions,
    this.onBack,
    this.allowCloud = false,
    this.autoApply = true,
    this.initialProject = 'my_project',
    this.modelParamsB,
    this.onOpenModels,
    this.installedModels = const [],
    this.currentModelKey,
    this.onSwitchModel,
  });

  final CodeProjects projects;
  final CodeChatBackend backend;
  final CodeAgentPermissions permissions;
  final VoidCallback? onBack;
  final bool allowCloud;
  final bool autoApply;
  final String initialProject;

  /// Model size in billions (0/null = unknown). <= 1.5 shows a warning.
  final double? modelParamsB;

  /// Opens the models page from the small-model warning.
  final VoidCallback? onOpenModels;

  /// Installed on-device chat models (never online ones) and the one in use.
  final List<InstalledLlm> installedModels;
  final String? currentModelKey;

  /// Host switches the agent to this installed model and passes a new
  /// [backend]. Offline only.
  final ValueChanged<String>? onSwitchModel;

  @override
  State<MobileCodeAgentPage> createState() => _MobileCodeAgentPageState();
}

class _MobileCodeAgentPageState extends State<MobileCodeAgentPage> {
  final Map<String, CodeAgentRunner> _runners = {};
  final Map<String, CodeStore> _stores = {};
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late String _project = widget.initialProject;
  CodeAgentRunner? _r;
  final Set<int> _open = {};
  final Map<int, TextEditingController> _names = {};
  String? _err;

  @override
  void initState() {
    super.initState();
    _switch(_project);
  }

  @override
  void didUpdateWidget(covariant MobileCodeAgentPage old) {
    super.didUpdateWidget(old);
    if (!identical(old.backend, widget.backend)) {
      for (final r in _runners.values) {
        r.backend = widget.backend;
      }
    }
  }

  @override
  void dispose() {
    _r?.removeListener(_onChange);
    _input.dispose();
    _scroll.dispose();
    for (final c in _names.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _switch(String name) async {
    try {
      var r = _runners[name];
      if (r == null) {
        final store = await widget.projects.open(name);
        _stores[name] = store;
        r = CodeAgentRunner(
          store: store,
          backend: widget.backend,
          permissions: widget.permissions,
          autoApply: widget.autoApply,
          allowCloud: widget.allowCloud,
        );
        _runners[name] = r;
      }
      _r?.removeListener(_onChange);
      r.addListener(_onChange);
      if (!mounted) return;
      setState(() {
        _project = name;
        _r = r;
        _err = null;
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'تعذّر فتح المشروع');
    }
  }

  Future<void> _send([String? text]) async {
    final r = _r;
    if (r == null) return;
    final t = (text ?? _input.text).trim();
    if (t.isEmpty || r.busy) return;
    _input.clear();
    await r.send(t);
  }

  void _openFiles() {
    final s = _stores[_project];
    if (s == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          body: SafeArea(
            child: MobileCodePage(
              store: s,
              projectName: _project,
              onBack: () => Navigator.of(c).pop(),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _projectsSheet() async {
    final names = await widget.projects.list();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            for (final n in {...names, _project})
              ListTile(
                key: Key('ag_proj_$n'),
                leading: Icon(
                  n == _project
                      ? Icons.folder_open_rounded
                      : Icons.folder_outlined,
                ),
                title: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(alignment: Alignment.centerLeft, child: Text(n)),
                ),
                onTap: () {
                  Navigator.pop(c);
                  _switch(n);
                },
              ),
            ListTile(
              key: const Key('ag_new_project'),
              leading: const Icon(Icons.add_rounded),
              title: const Text('مشروع جديد (فاضي)'),
              onTap: () {
                Navigator.pop(c);
                _newProject();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _newProject() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مشروع جديد'),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: c,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'my_app (حروف إنجليزية وأرقام و _ -)',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    if (!validProjectName(name)) {
      if (mounted)
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(const SnackBar(content: Text('اسم غير صالح')));
      return;
    }
    await _switch(name);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = _r;
    return Column(
      children: [
        PageHeader(
          title: 'موبايل كود',
          subtitle: _project,
          leading: RoundBackButton(onTap: widget.onBack ?? () {}),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('ag_projects'),
                tooltip: 'المشاريع',
                onPressed: _projectsSheet,
                icon: Icon(Icons.folder_copy_outlined, color: p.muted),
              ),
              IconButton(
                key: const Key('ag_files'),
                tooltip: 'الملفات والمحرر',
                onPressed: _openFiles,
                icon: Icon(Icons.code_rounded, color: p.muted),
              ),
            ],
          ),
        ),
        _bar(p, r),
        if (tooSmallForAgent(_currentParamsB())) _smallWarning(p),
        Expanded(
          child: r == null
              ? Center(
                  child: Text(_err ?? '...', style: TextStyle(color: p.muted)),
                )
              : _feed(p, r),
        ),
        _composer(p, r),
      ],
    );
  }

  Widget _smallWarning(RelayPalette p) => Container(
    key: const Key('ag_small_warn'),
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: p.amber.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: p.amber),
    ),
    child: Row(
      children: [
        Icon(Icons.warning_amber_rounded, color: p.amber, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'موديل صغير جداً للوكيل (1B أو أقل). غالباً بيكتب ملفات ناقصة أو غلط. الأفضل 4B أو أكبر.',
            style: TextStyle(color: p.ink, fontSize: 12, height: 1.4),
          ),
        ),
        if (widget.onOpenModels != null)
          TextButton(
            key: const Key('ag_open_models'),
            onPressed: widget.onOpenModels,
            child: const Text('النماذج'),
          ),
      ],
    ),
  );

  Widget _bar(RelayPalette p, CodeAgentRunner? r) {
    final cloud = widget.backend.isCloud;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                cloud ? Icons.cloud_outlined : Icons.memory_rounded,
                color: p.emerald,
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    r != null && r.blocked
                        ? 'هذا النموذج سحابي وما فعّلته.'
                        : '${widget.backend.label} · ${cloud ? 'يحتاج إنترنت' : 'على الجهاز'}',
                    key: const Key('ag_brain'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: r != null && r.blocked ? p.danger : p.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const Key('ag_perms'),
                tooltip: 'الصلاحيات',
                icon: Icon(Icons.shield_outlined, color: p.muted),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (c) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: CodeAgentPermissionsCard(
                        permissions: widget.permissions,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (r != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    key: const Key('ag_auto'),
                    label: Text(r.autoApply ? 'تلقائي' : 'اسألني'),
                    selected: r.autoApply,
                    onSelected: (v) => setState(() => r.autoApply = v),
                  ),
                  const SizedBox(width: 4),
                  FilterChip(
                    key: const Key('ag_project'),
                    label: const Text('مشروع'),
                    selected: r.projectOverride == true,
                    onSelected: (v) =>
                        setState(() => r.projectOverride = v ? true : null),
                  ),
                  const SizedBox(width: 4),
                  FilterChip(
                    key: const Key('ag_plan'),
                    label: const Text('خطة'),
                    selected: r.plan,
                    onSelected: (v) => setState(() => r.plan = v),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _feed(RelayPalette p, CodeAgentRunner r) {
    if (r.activities.isEmpty && !r.busy) return _welcome(p);
    final items = <Widget>[];
    for (var i = 0; i < r.activities.length; i++) {
      final a = r.activities[i];
      items.add(_row(p, r, a));
      // summary after the last activity of each finished run
      final last =
          i == r.activities.length - 1 || r.activities[i + 1].run != a.run;
      if (last && a.run > 0) {
        final run = r.runs[a.run - 1];
        final live = r.busy && a.run == r.runs.length;
        if (!live && run.changes.isNotEmpty) items.add(_summary(p, r, run));
      }
    }
    if (r.busy) items.add(_liveBubble(p, r));
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      children: items,
    );
  }

  Widget _welcome(RelayPalette p) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Icon(Icons.auto_awesome_rounded, color: p.emerald, size: 36),
      const SizedBox(height: 10),
      Text(
        'مشروعك فاضي وجاهز',
        style: TextStyle(
          color: p.ink,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'اكتب ما تريد وأنا أقرأ وأنشئ وأعدّل ملفات المشروع بنفسي، وكل تغيير فيه تراجع.',
        style: TextStyle(color: p.muted, height: 1.5),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < kCodeExamples.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SurfaceCard(
            key: Key('ag_ex_$i'),
            onTap: () => _send(kCodeExamples[i]),
            child: Text(kCodeExamples[i], style: TextStyle(color: p.ink)),
          ),
        ),
      const SizedBox(height: 6),
      Text(
        'الموديلات الصغيرة على الجهاز تنجح بالملفات الصغيرة والطلبات الواضحة. الملف الكبير ممكن ينقطع، وما بنطبّقه مقصوصاً.',
        style: TextStyle(color: p.muted, fontSize: 12, height: 1.5),
      ),
    ],
  );

  /// Params of the model that is loaded NOW. The constructor value is set at
  /// page open and goes stale after a model switch, so it is only the last
  /// fallback.
  double? _currentParamsB() {
    final k = widget.currentModelKey;
    if (k != null) {
      for (final m in widget.installedModels) {
        if (m.key == k && m.paramsB > 0) return m.paramsB;
      }
    }
    return paramsFromLabel(widget.backend.label) ?? widget.modelParamsB;
  }

  /// Text direction from the content: Arabic first letter -> RTL, Latin first
  /// letter -> LTR, otherwise RTL (the app default).
  static TextDirection _dirFor(String t) {
    for (final u in t.runes) {
      if ((u >= 0x0600 && u <= 0x06FF) ||
          (u >= 0x0750 && u <= 0x077F) ||
          (u >= 0xFB50 && u <= 0xFEFF)) {
        return TextDirection.rtl;
      }
      if ((u >= 0x41 && u <= 0x5A) || (u >= 0x61 && u <= 0x7A)) {
        return TextDirection.ltr;
      }
    }
    return TextDirection.rtl;
  }

  Widget _bidiText(String t, TextStyle st, {Key? key}) => Directionality(
    textDirection: _dirFor(t),
    child: Text(t, key: key, style: st, textAlign: TextAlign.start),
  );

  Widget _liveBubble(RelayPalette p, CodeAgentRunner r) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Container(
      key: const Key('ag_live'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: p.emerald),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: _bidiText(
              _stepText(r),
              TextStyle(color: p.muted, fontSize: 13),
              key: const Key('ag_step'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _row(RelayPalette p, CodeAgentRunner r, Activity a) {
    switch (a.kind) {
      case ActKind.user:
        return Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.mintSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: _bidiText(a.text, TextStyle(color: p.ink)),
          ),
        );
      case ActKind.say:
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
            child: _bidiText(a.text, TextStyle(color: p.ink)),
          ),
        );
      case ActKind.retry:
        return _retryCard(p, r, a);
      case ActKind.suggest:
        return _suggestCard(p, r, a);
      case ActKind.read:
        return _line(p, Icons.visibility_outlined, 'قرأ', a.path);
      case ActKind.list:
        return _line(p, Icons.list_alt_rounded, 'عرض الملفات', a.text);
      case ActKind.plan:
        return _line(p, Icons.checklist_rounded, '', a.text, color: p.amber);
      case ActKind.blocked:
        return _line(p, Icons.block_rounded, '', a.text, color: p.amber);
      case ActKind.error:
        return _line(
          p,
          Icons.error_outline_rounded,
          '',
          a.text,
          color: p.danger,
        );
      case ActKind.delete:
        return _deleteCard(p, r, a);
      case ActKind.edit:
      case ActKind.create:
        return _editCard(p, r, a);
    }
  }

  Widget _line(
    RelayPalette p,
    IconData ic,
    String verb,
    String what, {
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
    child: Row(
      children: [
        Icon(ic, size: 16, color: color ?? p.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                verb.isEmpty ? what : '$verb $what',
                style: TextStyle(color: color ?? p.muted, fontSize: 12.5),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _editCard(RelayPalette p, CodeAgentRunner r, Activity a) {
    final isNew = a.kind == ActKind.create;
    final open = _open.contains(a.id) || a.state == ActState.pending;
    final status = switch (a.state) {
      ActState.applied => isNew ? 'أنشأ' : 'عدّل',
      ActState.rejected => 'انرفض',
      ActState.pending => isNew ? 'ينتظر: إنشاء' : 'ينتظر: تعديل',
      ActState.done => a.text,
    };
    return SurfaceCard(
      key: Key('ag_act_${a.path}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      borderColor: a.state == ActState.pending ? p.amber : null,
      onTap: () => setState(
        () => open && a.state != ActState.pending
            ? _open.remove(a.id)
            : _open.add(a.id),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isNew ? Icons.note_add_outlined : Icons.edit_note_rounded,
                size: 18,
                color: p.emerald,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$status ${a.path}',
                      style: TextStyle(
                        color: p.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                '+${a.adds} -${a.dels}',
                style: TextStyle(color: p.muted, fontSize: 11.5),
              ),
            ],
          ),
          if (open) ...[const SizedBox(height: 6), _diff(p, a)],
          if (a.state == ActState.pending) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('ag_apply_${a.path}'),
                    onPressed: () => r.applyEdit(a),
                    child: const Text('طبّق'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('ag_reject_${a.path}'),
                  onPressed: () => r.reject(a),
                  child: const Text('ارفض'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _diff(RelayPalette p, Activity a) {
    final lines = a.diff
        .where((d) => d.kind != DiffKind.same)
        .take(60)
        .toList();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 200),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0xFF0B1512) : const Color(0xFFF4F8F6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in lines)
                Container(
                  color: d.kind == DiffKind.add
                      ? p.emerald.withValues(alpha: 0.18)
                      : p.danger.withValues(alpha: 0.18),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '${d.kind == DiffKind.add ? '+' : '-'} ${d.text}',
                    style: TextStyle(
                      color: p.ink,
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deleteCard(RelayPalette p, CodeAgentRunner r, Activity a) =>
      SurfaceCard(
        key: Key('ag_del_${a.path}'),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.delete_outline_rounded, color: p.danger, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'حذف ${a.path}',
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (a.state == ActState.pending)
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: Key('ag_delok_${a.path}'),
                      style: FilledButton.styleFrom(backgroundColor: p.danger),
                      onPressed: () => r.confirmDelete(a),
                      child: const Text('أكّد الحذف'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: Key('ag_delno_${a.path}'),
                    onPressed: () => r.reject(a),
                    child: const Text('ارفض'),
                  ),
                ],
              )
            else
              Text(
                a.state == ActState.applied ? 'انحذف (فيه تراجع)' : 'انرفض',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
          ],
        ),
      );

  Widget _summary(RelayPalette p, CodeAgentRunner r, AgentRun run) {
    return SurfaceCard(
      key: Key('ag_summary_${run.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      borderColor: p.emerald,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الملفات المتغيرة (${run.changes.length})',
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                key: Key('ag_undo_all_${run.id}'),
                onPressed: () => _undoAll(r, run),
                child: const Text('تراجع عن الكل'),
              ),
            ],
          ),
          for (final c in run.changes.values)
            Row(
              children: [
                Icon(
                  c.after == null
                      ? Icons.delete_outline_rounded
                      : c.before == null
                      ? Icons.note_add_outlined
                      : Icons.edit_note_rounded,
                  size: 16,
                  color: p.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        c.path,
                        style: TextStyle(color: p.ink, fontSize: 12.5),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: Key('ag_undo_${c.path}'),
                  tooltip: 'تراجع',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.undo_rounded, size: 18, color: p.emerald),
                  onPressed: () => _undoOne(r, run, c.path),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<bool> _confirmForce(String what) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الملف تغيّر بعد الوكيل'),
        content: Text('التراجع بيمسح تعديلاتك اللاحقة على $what. تكمل؟'),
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
    return ok == true;
  }

  Future<void> _undoOne(CodeAgentRunner r, AgentRun run, String path) async {
    var res = await r.undoFile(run, path);
    if (res == UndoResult.conflict && await _confirmForce(path)) {
      res = await r.undoFile(run, path, force: true);
    }
    if (res == UndoResult.failed && mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('تعذّر التراجع')));
    }
  }

  Future<void> _undoAll(CodeAgentRunner r, AgentRun run) async {
    final conflicts = await r.undoAll(run);
    if (conflicts.isEmpty || !mounted) return;
    if (await _confirmForce(conflicts.join(', '))) {
      for (final c in conflicts) {
        await r.undoFile(run, c, force: true);
      }
    }
  }

  Widget _retryCard(RelayPalette p, CodeAgentRunner r, Activity a) {
    final bigger = largerThan(widget.installedModels, widget.currentModelKey);
    final pending = a.state == ActState.pending;
    return SurfaceCard(
      key: Key('ag_retry_${a.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      borderColor: p.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_alt_outlined, color: p.amber, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  a.text,
                  style: TextStyle(color: p.ink, fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
          if (pending) ...[
            const SizedBox(height: 8),
            if (bigger != null && widget.onSwitchModel != null)
              FilledButton.icon(
                key: const Key('ag_retry_bigger'),
                onPressed: () {
                  widget.onSwitchModel!(bigger.key);
                  Future<void>.delayed(const Duration(milliseconds: 100), () {
                    if (mounted) r.retryLast();
                  });
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  bigger.paramsB > kAgentDefaultMaxParamsB
                      ? 'جرّب بـ ${bigger.label} (كبير، ممكن يبطّئ)'
                      : 'جرّب بـ ${bigger.label}',
                ),
              )
            else
              OutlinedButton.icon(
                key: const Key('ag_retry_models'),
                onPressed: widget.onOpenModels,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('نزّل موديلاً أكبر'),
              ),
            const SizedBox(height: 4),
            Text(
              'أوفلاين فقط: ما بنستعمل أي موديل أونلاين.',
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }

  String _stepText(CodeAgentRunner r) {
    final fp = r.filePlan;
    final chars = r.progressChars > 0 ? ' · كتب ${r.progressChars} حرف' : '';
    if (fp.isNotEmpty) {
      final i = fp.indexWhere((e) => e.status == 'doing');
      final cur = i >= 0 ? ' ${i + 1}/${fp.length} ${fp[i].path}' : '';
      return 'الوكيل يشتغل · ملف$cur$chars';
    }
    return 'الوكيل يشتغل · خطوة ${r.step}/${r.maxSteps}$chars';
  }

  Widget _suggestCard(RelayPalette p, CodeAgentRunner r, Activity a) {
    final c = _names.putIfAbsent(
      a.id,
      () => TextEditingController(text: a.path),
    );
    final lines = (a.content ?? '').split('\n').take(40).join('\n');
    return SurfaceCard(
      key: Key('ag_suggest_${a.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      borderColor: p.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.save_alt_rounded, color: p.amber, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  a.state == ActState.applied
                      ? 'انحفظ كملف'
                      : a.state == ActState.rejected
                      ? 'تجاهلته'
                      : 'الموديل كتب كوداً بدون صيغة ملف صحيحة. احفظه كملف؟',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (a.incomplete && a.state == ActState.pending)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'ممكن يكون ناقصاً (انقطع الرد). راجعه قبل الحفظ.',
                style: TextStyle(color: p.amber, fontSize: 12),
              ),
            ),
          if (a.state == ActState.pending) ...[
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 120),
                width: double.infinity,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: p.isDark
                      ? const Color(0xFF0B1512)
                      : const Color(0xFFF4F8F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    lines,
                    style: TextStyle(
                      color: p.ink,
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: Key('ag_sname_${a.id}'),
                controller: c,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'اسم الملف',
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('ag_ssave_${a.id}'),
                    onPressed: () async {
                      final ok = await r.saveSuggestion(a, c.text);
                      if (!ok && mounted) {
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'تعذّر الحفظ: اسم غير صالح أو الصلاحية مغلقة',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('احفظ كملف'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('ag_sno_${a.id}'),
                  onPressed: () => r.reject(a),
                  child: const Text('تجاهل'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _composer(RelayPalette p, CodeAgentRunner? r) {
    final busy = r?.busy ?? false;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('ag_input'),
                  controller: _input,
                  enabled: r != null && !r.blocked,
                  minLines: 1,
                  maxLines: 4,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: (r?.plan ?? false)
                        ? 'اطلب خطة (قراءة فقط)'
                        : 'اطلب من الوكيل شي...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              busy
                  ? IconButton(
                      key: const Key('ag_stop'),
                      onPressed: r!.stop,
                      icon: Icon(Icons.stop_circle_outlined, color: p.danger),
                    )
                  : IconButton(
                      key: const Key('ag_send'),
                      onPressed: r == null || r.blocked ? null : _send,
                      icon: Icon(Icons.send_rounded, color: p.emerald),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}
