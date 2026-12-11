import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges only metadata and transport commands. Audio stays with the reader.
class QuranMediaControls {
  QuranMediaControls() : _owner = ++_nextOwner;

  static const _channel = MethodChannel('com.instinct.relay/quran_media');
  static int _nextOwner = 0;
  static int? _boundOwner;
  final int _owner;
  bool _active = false;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void bind(Future<void> Function(String, Duration?) command) {
    if (!_supported) return;
    _boundOwner = _owner;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (_boundOwner != _owner ||
          !_active ||
          args is! Map ||
          args['owner'] != _owner)
        return;
      final ms = args['position'];
      await command(call.method, ms is int ? Duration(milliseconds: ms) : null);
    });
  }

  Future<void> update({
    required String title,
    required String reciter,
    required bool playing,
    required Duration at,
    required Duration? duration,
    required double speed,
  }) async {
    if (!_supported || _boundOwner != _owner || (!_active && !playing)) return;
    _active = true;
    await _send('update', {
      'title': title,
      'reciter': reciter,
      'playing': playing,
      'position': at.inMilliseconds,
      'duration': duration?.inMilliseconds ?? -1,
      'rate': speed,
    });
  }

  Future<void> clear() async {
    if (!_active) return;
    _active = false;
    await _send('clear', {});
  }

  void unbind() {
    if (_boundOwner != _owner) return;
    _boundOwner = null;
    _channel.setMethodCallHandler(null);
  }

  Future<void> _send(String method, Map<String, Object> data) async {
    try {
      await _channel.invokeMethod<void>(method, {'owner': _owner, ...data});
    } on MissingPluginException {
      // Desktop/test/unavailable plugin: inline transport still works.
    } on PlatformException catch (e) {
      debugPrint('Quran media controls: ${e.code}');
    }
  }
}
