import 'dart:async';

import 'package:flutter/foundation.dart';

/// Events a chat backend streams back for one user turn.
sealed class CodeAiEvent {
  const CodeAiEvent();
}

class AiText extends CodeAiEvent {
  const AiText(this.delta);
  final String delta;
}

/// The model proposes new full content for a file. Never applied automatically.
class AiEditProposal extends CodeAiEvent {
  const AiEditProposal(this.path, this.newContent);
  final String path;
  final String newContent;
}

/// The model asks to use a tool. Needs the user's explicit permission.
class AiToolRequest extends CodeAiEvent {
  const AiToolRequest(this.id, this.tool, this.args);
  final String id;
  final String tool; // read_file | list_files | run | git ...
  final Map<String, String> args;
}

/// The model proposes deleting a file. Needs permission AND a user confirm.
class AiDeleteProposal extends CodeAiEvent {
  const AiDeleteProposal(this.path);
  final String path;
}

/// Code the model wrote without a valid file block. Shown as a "save as
/// file" card; never applied on its own. [maybeIncomplete] = reply may have
/// been cut off.
class AiSaveSuggestion extends CodeAiEvent {
  const AiSaveSuggestion(this.name, this.content, this.maybeIncomplete);
  final String name;
  final String content;
  final bool maybeIncomplete;
}

/// The reply could not be read safely. Carries the raw text; nothing from it
/// is executed.
class AiUnreadable extends CodeAiEvent {
  const AiUnreadable(this.raw);
  final String raw;
}

/// How much the model has written so far (reply is parsed when it ends).
class AiProgress extends CodeAiEvent {
  const AiProgress(this.chars);
  final int chars;
}

class AiDone extends CodeAiEvent {
  const AiDone();
}

class AiError extends CodeAiEvent {
  const AiError(this.message);
  final String message;
}

class CodeAiMessage {
  const CodeAiMessage(this.role, this.text);
  final String role; // user | assistant | tool
  final String text;
}

abstract class CodeChatBackend {
  /// Shown to the user, e.g. the chosen offline model name.
  String get label;

  /// True when this backend sends data off the device.
  bool get isCloud;

  /// [plan] true means read-only planning: no edits will be applied.
  Stream<CodeAiEvent> send(List<CodeAiMessage> history, {required bool plan});
}

/// Tools the page may ever execute. Everything else is auto-denied.
const kAllowedCodeTools = {'read_file', 'list_files'};

/// Scripted backend for tests and previews. Not a real model.
class FakeCodeChatBackend implements CodeChatBackend {
  FakeCodeChatBackend(
    this.script, {
    this.label = 'نموذج تجريبي (وهمي)',
    this.isCloud = false,
  });
  final List<List<CodeAiEvent>> script; // one list per call
  int calls = 0;
  @override
  final String label;
  @override
  final bool isCloud;

  @override
  Stream<CodeAiEvent> send(
    List<CodeAiMessage> history, {
    required bool plan,
  }) async* {
    final i = calls++ < script.length ? calls - 1 : script.length - 1;
    for (final e in script[i]) {
      yield e;
    }
  }
}

enum DiffKind { same, add, del }

class DiffLine {
  const DiffLine(this.kind, this.text);
  final DiffKind kind;
  final String text;
}

/// Line diff by LCS. Inputs over [maxLines] fall back to del-all/add-all.
List<DiffLine> diffLines(String before, String after, {int maxLines = 2000}) {
  final a = before.isEmpty ? <String>[] : before.split('\n');
  final b = after.isEmpty ? <String>[] : after.split('\n');
  if (a.length > maxLines || b.length > maxLines) {
    return [
      for (final l in a) DiffLine(DiffKind.del, l),
      for (final l in b) DiffLine(DiffKind.add, l),
    ];
  }
  final n = a.length, m = b.length;
  final t = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      t[i][j] = a[i] == b[j]
          ? t[i + 1][j + 1] + 1
          : (t[i + 1][j] >= t[i][j + 1] ? t[i + 1][j] : t[i][j + 1]);
    }
  }
  final out = <DiffLine>[];
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      out.add(DiffLine(DiffKind.same, a[i]));
      i++;
      j++;
    } else if (t[i + 1][j] >= t[i][j + 1]) {
      out.add(DiffLine(DiffKind.del, a[i++]));
    } else {
      out.add(DiffLine(DiffKind.add, b[j++]));
    }
  }
  while (i < n) {
    out.add(DiffLine(DiffKind.del, a[i++]));
  }
  while (j < m) {
    out.add(DiffLine(DiffKind.add, b[j++]));
  }
  return out;
}

class CodeSession {
  CodeSession(this.id, this.title);
  final String id;
  String title;
  final List<CodeAiMessage> messages = [];
}

/// In-memory sessions (persistence comes later, with the real storage root).
class CodeSessionStore {
  final List<CodeSession> sessions = [];
  int _n = 0;

  CodeSession create() {
    final s = CodeSession('s${++_n}', 'جلسة $_n');
    sessions.insert(0, s);
    return s;
  }

  void delete(String id) => sessions.removeWhere((s) => s.id == id);
}

/// What agent mode may do. All of it stays inside the project folder.
/// Defaults: read/edit/create on, delete off, run code and Git unavailable.
class CodeAgentPermissions extends ChangeNotifier {
  CodeAgentPermissions({
    this.readFiles = true,
    this.editFiles = true,
    this.createFiles = true,
    this.deleteFiles = false,
  });
  bool readFiles, editFiles, createFiles, deleteFiles;

  /// Not built yet: always false, shown as "soon" in the UI.
  bool get runCode => false;
  bool get git => false;

  void set({bool? read, bool? edit, bool? create, bool? delete}) {
    readFiles = read ?? readFiles;
    editFiles = edit ?? editFiles;
    createFiles = create ?? createFiles;
    deleteFiles = delete ?? deleteFiles;
    notifyListeners();
  }
}
