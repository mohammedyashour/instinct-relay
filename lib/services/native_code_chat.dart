import 'dart:async';

import 'package:flutter/services.dart';

import 'code_ai.dart';

const kCodeAiChannel = 'com.instinct.relay/app';
const kCodeAiMaxTokens = 1024;
const kCodeAiTemp = 0.2;
const kCodeAiIdle = Duration(seconds: 90);
const kCodeAiMaxHistory = 12;
const kCodeAiMaxToolChars = 6000;

/// Parses the model's raw text stream into [CodeAiEvent]s.
/// Block syntax:
///   <<file path="a.dart">> ...content... <<end>>
///   <<delete path="a.dart"/>>
///   <<tool name="read_file" path="a.dart"/>>
/// Tags may be split across chunks. A file block that never reaches <<end>>
/// is dropped and reported (never applied half-written).
class CodeStreamParser {
  final StringBuffer _buf = StringBuffer();
  String? _filePath;
  final StringBuffer _file = StringBuffer();
  int _toolN = 0;

  static final _fileOpen = RegExp(r'<<file\s+path="([^"]*)"\s*>>');
  static final _delTag = RegExp(r'<<delete\s+path="([^"]*)"\s*/>>');
  static final _toolTag = RegExp(r'<<tool\s+([^>]*?)/>>');
  static final _attr = RegExp(r'([A-Za-z_]+)="([^"]*)"');

  List<CodeAiEvent> feed(String chunk) {
    _buf.write(chunk);
    return _drain(final_: false);
  }

  /// Call when the stream is over.
  List<CodeAiEvent> finish() {
    final out = _drain(final_: true);
    if (_filePath != null) {
      out.add(AiError('الملف $_filePath ما اكتمل (انقطع الرد). ما طبّقته.'));
      _filePath = null;
      _file.clear();
    }
    return out;
  }

  List<CodeAiEvent> _drain({required bool final_}) {
    final out = <CodeAiEvent>[];
    var s = _buf.toString();
    _buf.clear();
    while (true) {
      if (_filePath != null) {
        _file.write(s);
        s = '';
        final all = _file.toString();
        final end = all.indexOf('<<end>>');
        if (end < 0) {
          // keep a possible partial "<<end>>" at the tail inside _file
          break;
        }
        var content = all.substring(0, end);
        if (content.startsWith('\r\n')) {
          content = content.substring(2);
        } else if (content.startsWith('\n')) {
          content = content.substring(1);
        }
        if (content.endsWith('\n')) {
          content = content.substring(0, content.length - 1);
        }
        out.add(AiEditProposal(_filePath!, content));
        _filePath = null;
        _file.clear();
        s = all.substring(end + '<<end>>'.length);
        continue;
      }
      final i = s.indexOf('<<');
      if (i < 0) {
        if (s.isNotEmpty) {
          // hold back a trailing single '<' that may start a tag
          if (!final_ && s.endsWith('<')) {
            out.add(AiText(s.substring(0, s.length - 1)));
            _buf.write('<');
          } else {
            out.add(AiText(s));
          }
        }
        break;
      }
      if (i > 0) {
        out.add(AiText(s.substring(0, i)));
        s = s.substring(i);
      }
      // s starts with '<<'
      final f = _fileOpen.matchAsPrefix(s);
      if (f != null) {
        _filePath = f.group(1)!;
        s = s.substring(f.end);
        continue;
      }
      final d = _delTag.matchAsPrefix(s);
      if (d != null) {
        out.add(AiDeleteProposal(d.group(1)!));
        s = s.substring(d.end);
        continue;
      }
      final t = _toolTag.matchAsPrefix(s);
      if (t != null) {
        final attrs = <String, String>{
          for (final m in _attr.allMatches(t.group(1)!))
            m.group(1)!: m.group(2)!,
        };
        final name = attrs.remove('name') ?? '';
        out.add(AiToolRequest('t${++_toolN}', name, attrs));
        s = s.substring(t.end);
        continue;
      }
      // Could be a tag still arriving: wait unless it is clearly not one.
      final close = s.indexOf('>>');
      if (!final_ && close < 0 && s.length < 400) {
        _buf.write(s);
        break;
      }
      // Not one of ours: pass the '<<' through as text and move on.
      out.add(const AiText('<<'));
      s = s.substring(2);
    }
    return out;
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
      'You are a coding assistant inside a phone IDE. Work only on files of the current project. Be brief.',
    )
    ..writeln(
      'To change or create a file, output the COMPLETE new file exactly like:',
    )
    ..writeln('<<file path="relative/path.ext">>')
    ..writeln('full content')
    ..writeln('<<end>>')
    ..writeln('To delete a file: <<delete path="relative/path.ext"/>>')
    ..writeln(
      'To read a file: <<tool name="read_file" path="relative/path.ext"/>> ; to list files: <<tool name="list_files"/>>',
    )
    ..writeln(
      'Use relative paths only. Never output partial files. You cannot run code or use Git.',
    );
  if (plan) {
    b.writeln(
      'PLAN MODE: read-only, propose only. Describe the plan in short steps; nothing will be applied.',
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
