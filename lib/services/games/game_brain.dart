import 'dart:async';

import 'package:flutter/services.dart';

import '../native_code_chat.dart';

/// One answer from a game model call.
class GameReply {
  const GameReply.ok(this.text) : error = null;
  const GameReply.fail(this.error) : text = null;
  final String? text;

  /// User-displayable Arabic error when the call failed.
  final String? error;
  bool get ok => text != null;
}

/// How a game asks an installed on-device model for one short answer.
/// Offline only; implementations must never reach the network.
abstract class GameBrain {
  /// Installed model key this brain uses (null = the chat-selected model).
  String? get modelKey;

  /// One short completion. Sequential only: the engine runs one generation
  /// at a time under a global lock, so callers never run these in parallel.
  Future<GameReply> complete(String system, String prompt);

  /// Cancel any in-flight generation (page closed mid-turn).
  Future<void> cancel();
}

/// Game calls over the existing codeAiStart channel with a game-specific
/// system prompt. A different [modelKey] reloads the engine on the native
/// side (seconds); an unknown/uninstalled key fails, never silently swaps.
class GameModelClient implements GameBrain {
  GameModelClient({
    this.modelKey,
    MethodChannel? channel,
    NativeCodeAiBridge? bridge,
    this.maxTokens = 32,
    this.temp = 0.7,
    this.idle = const Duration(seconds: 60),
  }) : _channel = channel ?? const MethodChannel(kCodeAiChannel),
       _bridge =
           bridge ??
           (channel == null
               ? NativeCodeAiBridge.shared
               : NativeCodeAiBridge(channel));

  @override
  final String? modelKey;
  final MethodChannel _channel;
  final NativeCodeAiBridge _bridge;
  final int maxTokens;
  final double temp;
  final Duration idle;
  int _n = 0;
  String? _activeId;

  @override
  Future<GameReply> complete(String system, String prompt) async {
    final id = 'gm${DateTime.now().microsecondsSinceEpoch}_${++_n}';
    _activeId = id;
    final buf = StringBuffer();
    final done = Completer<GameReply>();
    Timer? timer;
    late final StreamSubscription<Map<String, dynamic>> sub;

    Future<void> end(GameReply r) async {
      if (done.isCompleted) return;
      done.complete(r);
      timer?.cancel();
      await sub.cancel();
      _bridge.close(id);
      if (identical(_activeId, id)) _activeId = null;
    }

    sub = _bridge.open(id).listen((m) {
      switch (m['kind']) {
        case 'text':
          buf.write(m['delta']?.toString() ?? '');
        case 'done':
          final full = m['full']?.toString() ?? '';
          end(GameReply.ok(buf.isNotEmpty ? buf.toString() : full));
        case 'error':
          end(GameReply.fail(m['message']?.toString() ?? 'خطأ من النموذج'));
      }
    });

    timer = Timer(idle, () {
      end(const GameReply.fail('النموذج توقف عن الرد (انتهت المهلة).'));
      _channel
          .invokeMethod<void>('codeAiCancel', {'id': id})
          .catchError((_) {});
    });

    try {
      final ok = await _channel.invokeMethod<bool>('codeAiStart', {
        'id': id,
        'system': system,
        'roles': const ['user'],
        'texts': [prompt],
        'maxTokens': maxTokens,
        'temp': temp,
        if (modelKey != null) 'model': modelKey,
      });
      if (ok != true) {
        await end(
          const GameReply.fail('ما قدرت أشغّل الموديل. تأكد أنه منزّل.'),
        );
      }
    } catch (_) {
      await end(const GameReply.fail('تعذّر تشغيل النموذج على الجهاز.'));
    }
    return done.future;
  }

  @override
  Future<void> cancel() async {
    final id = _activeId;
    if (id == null) return;
    _activeId = null;
    try {
      await _channel.invokeMethod<void>('codeAiCancel', {'id': id});
    } catch (_) {}
  }
}

/// Scripted brain for tests and previews. Not a real model.
class FakeGameBrain implements GameBrain {
  FakeGameBrain(this.replies, {this.modelKey});
  final List<GameReply> replies;
  int calls = 0;
  final List<String> prompts = [];
  @override
  final String? modelKey;

  @override
  Future<GameReply> complete(String system, String prompt) async {
    prompts.add(prompt);
    final i = calls++ < replies.length ? calls - 1 : replies.length - 1;
    return replies[i];
  }

  @override
  Future<void> cancel() async {}
}
