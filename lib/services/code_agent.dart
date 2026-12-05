import 'dart:async';

import 'package:flutter/foundation.dart';

import 'code_ai.dart';
import 'code_workspace.dart';

const kAgentMaxSteps = 6;

enum ActKind {
  user,
  say,
  read,
  list,
  edit,
  create,
  delete,
  plan,
  blocked,
  error,
}

enum ActState { done, pending, applied, rejected }

class Activity {
  Activity(this.id, this.kind, {this.path = '', this.text = '', this.run = 0});
  final int id;
  final ActKind kind;
  final String path;
  String text;
  final int run;
  ActState state = ActState.done;
  List<DiffLine> diff = const [];
  String? content; // proposed new content (edit/create)
  String? before; // existing content, null if the file is new
  int get adds => diff.where((d) => d.kind == DiffKind.add).length;
  int get dels => diff.where((d) => d.kind == DiffKind.del).length;
}

/// One file changed during a run. [before] null = file did not exist,
/// [after] null = file was deleted.
class ChangeRec {
  ChangeRec(this.path, this.before);
  final String path;
  final String? before;
  String? after;
}

class AgentRun {
  AgentRun(this.id, this.prompt);
  final int id;
  final String prompt;
  final Map<String, ChangeRec> changes = {};
}

enum UndoResult { ok, conflict, failed }

/// The agent loop: one prompt in, many project steps out. UI-free so it can
/// be tested. Everything stays inside [store] (the project folder).
class CodeAgentRunner extends ChangeNotifier {
  CodeAgentRunner({
    required this.store,
    required this.backend,
    required this.permissions,
    this.autoApply = true,
    this.allowCloud = false,
    this.maxSteps = kAgentMaxSteps,
  });

  final CodeStore store;
  final CodeChatBackend backend;
  final CodeAgentPermissions permissions;
  final bool allowCloud;
  final int maxSteps;
  bool autoApply;
  bool plan = false;

  final List<CodeAiMessage> messages = [];
  final List<Activity> activities = [];
  final List<AgentRun> runs = [];
  bool busy = false;
  int step = 0;
  bool _stop = false;
  int _n = 0;

  bool get blocked => backend.isCloud && !allowCloud;

  void _add(Activity a) {
    activities.add(a);
    notifyListeners();
  }

  void stop() {
    if (!busy) return;
    _stop = true;
    notifyListeners();
  }

  Future<void> send(String text) async {
    final t = text.trim();
    if (t.isEmpty || busy) return;
    if (blocked) {
      _add(
        Activity(++_n, ActKind.error, text: 'هذا النموذج سحابي وما فعّلته.'),
      );
      return;
    }
    final run = AgentRun(runs.length + 1, t);
    runs.add(run);
    messages.add(CodeAiMessage('user', t));
    _add(Activity(++_n, ActKind.user, text: t, run: run.id));
    busy = true;
    _stop = false;
    step = 0;
    notifyListeners();
    try {
      while (!_stop && step < maxSteps) {
        step++;
        notifyListeners();
        final again = await _turn(run);
        if (!again) break;
      }
      if (!_stop && step >= maxSteps) {
        _add(
          Activity(
            ++_n,
            ActKind.say,
            text: 'وصلت لحد الخطوات ($maxSteps). كمّل بطلب جديد إذا بدك.',
            run: run.id,
          ),
        );
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// One backend call. True when a tool result should go back to the model.
  Future<bool> _turn(AgentRun run) async {
    final say = Activity(++_n, ActKind.say, run: run.id);
    var sayShown = false;
    var toolRan = false;
    final applied = <String>[];
    try {
      await for (final e in backend.send(List.of(messages), plan: plan)) {
        if (_stop) break;
        switch (e) {
          case AiText():
            say.text += e.delta;
            if (!sayShown) {
              activities.add(say);
              sayShown = true;
            }
          case AiEditProposal():
            final r = await _edit(run, e);
            if (r != null) applied.add(r);
          case AiDeleteProposal():
            await _delete(run, e);
          case AiToolRequest():
            if (await _tool(run, e)) toolRan = true;
          case AiError():
            _add(Activity(++_n, ActKind.error, text: e.message, run: run.id));
          case AiDone():
            break;
        }
        notifyListeners();
      }
    } catch (_) {
      _add(
        Activity(
          ++_n,
          ActKind.error,
          text: 'خطأ في الاتصال بالنموذج',
          run: run.id,
        ),
      );
    }
    if (say.text.trim().isNotEmpty)
      messages.add(CodeAiMessage('assistant', say.text));
    if (applied.isNotEmpty) {
      messages.add(CodeAiMessage('tool', 'Saved: ${applied.join(', ')}'));
    }
    return toolRan && !_stop;
  }

  bool _okPath(String p) => cleanCodePath(p) == p;

  /// Returns the path when it was written right away.
  Future<String?> _edit(AgentRun run, AiEditProposal e) async {
    if (!_okPath(e.path)) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          text: 'تجاهلت مساراً خارج المشروع: ${e.path}',
          run: run.id,
        ),
      );
      return null;
    }
    if (plan) {
      _add(
        Activity(
          ++_n,
          ActKind.plan,
          path: e.path,
          text: 'خطة: تعديل ${e.path}',
          run: run.id,
        ),
      );
      return null;
    }
    final existed = (await store.list()).contains(e.path);
    final ok = existed ? permissions.editFiles : permissions.createFiles;
    if (!ok) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          path: e.path,
          text: 'منعت ${existed ? 'تعديل' : 'إنشاء'} ${e.path}: الصلاحية مغلقة',
          run: run.id,
        ),
      );
      return null;
    }
    String? before;
    if (existed) {
      try {
        before = await store.read(e.path);
      } catch (_) {
        _add(
          Activity(
            ++_n,
            ActKind.blocked,
            path: e.path,
            text: 'ما قدرت أقرأ ${e.path} قبل التعديل',
            run: run.id,
          ),
        );
        return null;
      }
    }
    final a =
        Activity(
            ++_n,
            existed ? ActKind.edit : ActKind.create,
            path: e.path,
            run: run.id,
          )
          ..content = e.newContent
          ..before = before
          ..diff = diffLines(before ?? '', e.newContent);
    if (before == e.newContent) {
      a.text = 'بدون تغيير';
      _add(a);
      return null;
    }
    a.state = ActState.pending;
    _add(a);
    if (autoApply) {
      await applyEdit(a);
      return a.state == ActState.applied ? a.path : null;
    }
    return null;
  }

  AgentRun? _runOf(Activity a) {
    for (final r in runs) {
      if (r.id == a.run) return r;
    }
    return null;
  }

  Future<void> applyEdit(Activity a) async {
    if (a.state != ActState.pending || a.content == null) return;
    try {
      await store.write(a.path, a.content!);
    } catch (_) {
      a.text = 'تعذّرت الكتابة';
      a.state = ActState.rejected;
      notifyListeners();
      return;
    }
    final run = _runOf(a);
    if (run != null) {
      final rec = run.changes.putIfAbsent(
        a.path,
        () => ChangeRec(a.path, a.before),
      );
      rec.after = a.content;
    }
    a.state = ActState.applied;
    notifyListeners();
  }

  void reject(Activity a) {
    if (a.state == ActState.pending) {
      a.state = ActState.rejected;
      notifyListeners();
    }
  }

  Future<void> _delete(AgentRun run, AiDeleteProposal e) async {
    if (!_okPath(e.path)) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          text: 'تجاهلت حذفاً خارج المشروع: ${e.path}',
          run: run.id,
        ),
      );
      return;
    }
    if (plan) {
      _add(
        Activity(
          ++_n,
          ActKind.plan,
          path: e.path,
          text: 'خطة: حذف ${e.path}',
          run: run.id,
        ),
      );
      return;
    }
    if (!permissions.deleteFiles) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          path: e.path,
          text: 'منعت حذف ${e.path}: صلاحية الحذف مغلقة',
          run: run.id,
        ),
      );
      return;
    }
    if (!(await store.list()).contains(e.path)) return;
    String before = '';
    try {
      before = await store.read(e.path);
    } catch (_) {}
    // Deleting always waits for the user, even in auto mode.
    _add(
      Activity(++_n, ActKind.delete, path: e.path, run: run.id)
        ..before = before
        ..state = ActState.pending,
    );
  }

  Future<void> confirmDelete(Activity a) async {
    if (a.state != ActState.pending || a.kind != ActKind.delete) return;
    try {
      await store.delete(a.path);
    } catch (_) {
      return;
    }
    final run = _runOf(a);
    if (run != null) {
      final rec = run.changes.putIfAbsent(
        a.path,
        () => ChangeRec(a.path, a.before),
      );
      rec.after = null;
    }
    a.state = ActState.applied;
    notifyListeners();
  }

  /// True when the model should get the result back.
  Future<bool> _tool(AgentRun run, AiToolRequest e) async {
    if (!kAllowedCodeTools.contains(e.tool)) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          text: 'رفضت أداة غير مدعومة بعد: ${e.tool}',
          run: run.id,
        ),
      );
      return false;
    }
    if (!permissions.readFiles) {
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          text: 'منعت قراءة الملفات: الصلاحية مغلقة',
          run: run.id,
        ),
      );
      messages.add(
        const CodeAiMessage('tool', 'Denied: reading files is turned off.'),
      );
      return true;
    }
    final path = e.args['path'] ?? '';
    try {
      if (e.tool == 'read_file') {
        if (!_okPath(path)) throw ArgumentError('path');
        final c = await store.read(path);
        messages.add(CodeAiMessage('tool', 'read_file $path:\n$c'));
        _add(Activity(++_n, ActKind.read, path: path, run: run.id));
      } else {
        final l = await store.list();
        messages.add(CodeAiMessage('tool', 'list_files:\n${l.join('\n')}'));
        _add(
          Activity(++_n, ActKind.list, text: '${l.length} ملف', run: run.id),
        );
      }
    } catch (_) {
      messages.add(CodeAiMessage('tool', '${e.tool} failed for "$path".'));
      _add(
        Activity(
          ++_n,
          ActKind.blocked,
          path: path,
          text: 'ما قدرت أقرأ $path',
          run: run.id,
        ),
      );
    }
    return true;
  }

  Future<UndoResult> undoFile(
    AgentRun run,
    String path, {
    bool force = false,
  }) async {
    final rec = run.changes[path];
    if (rec == null) return UndoResult.ok;
    try {
      String? now;
      try {
        now = await store.read(path);
      } catch (_) {}
      if (!force && now != rec.after) return UndoResult.conflict;
      if (rec.before == null) {
        await store.delete(path);
      } else {
        await store.write(path, rec.before!);
      }
      run.changes.remove(path);
      notifyListeners();
      return UndoResult.ok;
    } catch (_) {
      return UndoResult.failed;
    }
  }

  /// Returns the paths that need a forced undo (user edited them later).
  Future<List<String>> undoAll(AgentRun run) async {
    final conflicts = <String>[];
    for (final p in run.changes.keys.toList()) {
      if (await undoFile(run, p) == UndoResult.conflict) conflicts.add(p);
    }
    return conflicts;
  }
}

/// Project folders. Each project is its own folder under one private root.
abstract class CodeProjects {
  Future<List<String>> list();
  Future<CodeStore> open(String name);
}

final _projName = RegExp(r'^[A-Za-z0-9_\-]{1,40}$');
bool validProjectName(String n) => _projName.hasMatch(n);

class MemoryCodeProjects implements CodeProjects {
  final Map<String, MemoryCodeStore> _p = {};
  @override
  Future<List<String>> list() async => _p.keys.toList()..sort();
  @override
  Future<CodeStore> open(String name) async {
    if (!validProjectName(name)) throw ArgumentError('bad name');
    return _p.putIfAbsent(name, () => MemoryCodeStore());
  }
}
