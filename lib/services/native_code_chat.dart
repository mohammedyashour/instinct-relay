import 'dart:async';

import 'package:flutter/services.dart';

import 'code_ai.dart';
import 'code_reply_parser.dart';

const kCodeAiChannel = 'com.instinct.relay/app';
const kCodeAiMaxTokens = 1024;
const kCodeAiTemp = 0.2;
const kCodeAiIdle = Duration(seconds: 90);
const kCodeAiMaxHistory = 12;
const kCodeAiMaxToolChars = 6000;

/// Collects the model's raw text and parses the whole reply when it ends
/// (see [parseModelReply]). While it streams, only progress is reported:
/// raw code never lands in the chat.
class CodeStreamParser {
  final StringBuffer _buf = StringBuffer();

  List<CodeAiEvent> feed(String chunk) {
    _buf.write(chunk);
    return chunk.isEmpty ? const [] : [AiProgress(_buf.length)];
  }

  /// Call when the stream is over.
  List<CodeAiEvent> finish() {
    final text = _buf.toString();
    _buf.clear();
    final r = parseModelReplyChecked(text);
    return r.unreadable ? [AiUnreadable(text)] : r.events;
  }
}

/// Installs one native handler and routes codeAiEvent by request id.
class NativeCodeAiBridge {
  NativeCodeAiBridge([MethodChannel? channel])
    : channel = channel ?? const MethodChannel(kCodeAiChannel) {
    this.channel.setMethodCallHandler(handle);
  }

  static NativeCodeAiBridge? _shared;
  static NativeCodeAiBridge get shared => _shared ??= NativeCodeAiBridge();

  final MethodChannel channel;
  final Map<String, StreamController<Map<String, dynamic>>> _routes = {};

  Future<dynamic> handle(MethodCall call) async {
    if (call.method != 'codeAiEvent') return null;
    final a = call.arguments;
    if (a is! Map) return null;
    final m = Map<String, dynamic>.from(a);
    _routes[m['id']?.toString()]?.add(m);
    return null;
  }

  Stream<Map<String, dynamic>> open(String id) {
    final c = StreamController<Map<String, dynamic>>();
    _routes[id] = c;
    return c.stream;
  }

  void close(String id) {
    _routes.remove(id)?.close();
  }
}

String codeAiSystemPrompt({required bool plan}) {
  final b = StringBuffer()
    ..writeln(
      'You are a coding agent inside a phone IDE. You work ONLY by writing project files.',
    )
    ..writeln('RULES:')
    ..writeln(
      '1. NEVER print code in your chat reply. ALL code goes inside file blocks.',
    )
    ..writeln(
      '2. A file block looks EXACTLY like this (copy it, double angle brackets, path in quotes):',
    )
    ..writeln('<<file path="index.html">>')
    ..writeln('...complete file content...')
    ..writeln('<<end>>')
    ..writeln(
      '3. Always write the COMPLETE file, then <<end>> alone on its own line. Never write half a file.',
    )
    ..writeln(
      '4. At most one short sentence before the block. No markdown fences. No other tags.',
    )
    ..writeln('5. Use relative paths only (for example css/style.css).')
    ..writeln(
      '6. To read a file: <<tool name="read_file" path="x.txt"/>>  To list files: <<tool name="list_files"/>>',
    )
    ..writeln(
      '7. To delete a file: <<delete path="x.txt"/>>  You cannot run code or use Git.',
    )
    ..writeln(
      '8. LANGUAGE: write your reply in the same language as the user\'s last message. If the user writes Arabic, every sentence you write (before the file block, plans, summaries) MUST be Arabic. Code, file names and file contents stay as the project needs.',
    )
    ..writeln()
    ..writeln('EXAMPLE 1')
    ..writeln('User: create a page with a heading and a button')
    ..writeln('Assistant: I created the page.')
    ..writeln('<<file path="index.html">>')
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html>')
    ..writeln('<body>')
    ..writeln('  <h1>Hello</h1>')
    ..writeln("  <button onclick=\"alert('hi')\">Click</button>")
    ..writeln('</body>')
    ..writeln('</html>')
    ..writeln('<<end>>')
    ..writeln()
    ..writeln('EXAMPLE 2')
    ..writeln('User: add a stylesheet')
    ..writeln('Assistant: Added the stylesheet and linked it.')
    ..writeln('<<file path="style.css">>')
    ..writeln('h1 { color: green; }')
    ..writeln('<<end>>')
    ..writeln('<<file path="index.html">>')
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html><head><link rel="stylesheet" href="style.css"></head>')
    ..writeln('<body><h1>Hello</h1></body></html>')
    ..writeln('<<end>>')
    ..writeln()
    ..writeln('EXAMPLE 3')
    ..writeln('User: اعمل صفحة فيها عنوان')
    ..writeln('Assistant: سويت الصفحة.')
    ..writeln('<<file path="index.html">>')
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html><body><h1>مرحبا</h1></body></html>')
    ..writeln('<<end>>');
  if (plan) {
    b.writeln(
      'PLAN MODE: read-only, propose only. Describe the plan in short steps, in the language of the user\'s message; nothing will be applied.',
    );
  }
  return b.toString();
}

/// Offline-only chat backend on the downloaded model. Never reaches the cloud.
class NativeCodeChatBackend implements CodeChatBackend {
  NativeCodeChatBackend({
    required this.label,
    MethodChannel? channel,
    NativeCodeAiBridge? bridge,
    this.modelKey,
    this.idle = kCodeAiIdle,
    this.maxTokens = kCodeAiMaxTokens,
    this.temp = kCodeAiTemp,
  }) : _bridge =
           bridge ??
           (channel == null
               ? NativeCodeAiBridge.shared
               : NativeCodeAiBridge(channel)),
       _channel = channel ?? const MethodChannel(kCodeAiChannel);

  @override
  final String label;
  @override
  bool get isCloud => false;

  final NativeCodeAiBridge _bridge;
  final MethodChannel _channel;

  /// Installed model to use for the agent (null = the chat-selected one).
  final String? modelKey;
  final Duration idle;
  final int maxTokens;
  final double temp;
  int _n = 0;

  @override
  Stream<CodeAiEvent> send(List<CodeAiMessage> history, {required bool plan}) {
    final id = 'ca${DateTime.now().microsecondsSinceEpoch}_${++_n}';
    final out = StreamController<CodeAiEvent>();
    StreamSubscription<Map<String, dynamic>>? sub;
    Timer? timer;
    var finished = false;
    var gotDelta = false;
    final parser = CodeStreamParser();

    Future<void> end({bool cancelNative = false}) async {
      if (finished) return;
      finished = true;
      timer?.cancel();
      await sub?.cancel();
      _bridge.close(id);
      if (cancelNative) {
        try {
          await _channel.invokeMethod<void>('codeAiCancel', {'id': id});
        } catch (_) {}
      }
      if (!out.isClosed) await out.close();
    }

    void arm() {
      timer?.cancel();
      timer = Timer(idle, () {
        out.add(const AiError('النموذج توقف عن الرد (انتهت المهلة).'));
        end(cancelNative: true);
      });
    }

    out.onCancel = () => end(cancelNative: true);
    out.onListen = () async {
      final win = history.length > kCodeAiMaxHistory
          ? history.sublist(history.length - kCodeAiMaxHistory)
          : history;
      final roles = <String>[];
      final texts = <String>[];
      for (final m in win) {
        if (m.role == 'tool') {
          roles.add('user');
          final t = m.text.length > kCodeAiMaxToolChars
              ? '${m.text.substring(0, kCodeAiMaxToolChars)}\n[...truncated]'
              : m.text;
          texts.add('Tool result:\n$t');
        } else {
          roles.add(m.role == 'assistant' ? 'assistant' : 'user');
          texts.add(m.text);
        }
      }
      sub = _bridge.open(id).listen((m) {
        if (finished) return;
        arm();
        switch (m['kind']) {
          case 'text':
            final d = m['delta']?.toString() ?? '';
            if (d.isNotEmpty) gotDelta = true;
            for (final e in parser.feed(d)) {
              out.add(e);
            }
          case 'done':
            if (!gotDelta && (m['full']?.toString() ?? '').isNotEmpty) {
              for (final e in parser.feed(m['full'].toString())) {
                out.add(e);
              }
            }
            for (final e in parser.finish()) {
              out.add(e);
            }
            out.add(const AiDone());
            end();
          case 'error':
            out.add(AiError(m['message']?.toString() ?? 'خطأ من النموذج'));
            end();
        }
      });
      arm();
      try {
        final ok = await _channel.invokeMethod<bool>('codeAiStart', {
          'id': id,
          'system': codeAiSystemPrompt(plan: plan),
          'roles': roles,
          'texts': texts,
          'maxTokens': maxTokens,
          'temp': temp,
          if (modelKey != null) 'model': modelKey,
        });
        if (ok != true && !finished) {
          out.add(
            const AiError(
              'ما في موديل منزَّل جاهز. نزّل موديلاً من صفحة النماذج.',
            ),
          );
          await end();
        }
      } catch (_) {
        if (!finished) {
          out.add(const AiError('تعذّر تشغيل النموذج على الجهاز.'));
          await end();
        }
      }
    };
    return out.stream;
  }
}
