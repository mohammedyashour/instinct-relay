import 'package:flutter/services.dart';

/// One entry in the in-memory trail of link-token requests (for QA/diagnostics).
class LinkTokenCall {
  LinkTokenCall(this.at, this.from, this.reused);
  final DateTime at;
  final String from;
  final bool reused;
  @override
  String toString() => '${at.toIso8601String()} $from${reused ? ' (reused)' : ''}';
}

/// Single entry point for issuing the pairing token from the UI.
///
/// - Every call carries a caller tag (`from`) that the native side can log.
/// - Calls are single-flight: a second call while one is running shares it.
/// - A token issued less than [reuseWindow] ago is returned again instead of
///   issuing a newer one (a newer token kills the older one, which may be the
///   QR Instinct already received). `force: true` bypasses this (used by the
///   5-minute rotation, which wants a replacement on purpose).
class LinkToken {
  static const _channel = MethodChannel('com.instinct.relay/app');
  static const reuseWindow = Duration(seconds: 90);

  static Future<Map<String, dynamic>>? _inflight;
  static Map<String, dynamic>? _last;
  static DateTime? _lastAt;
  static final List<LinkTokenCall> trail = [];

  static void reset() {
    _last = null;
    _lastAt = null;
  }

  static Future<Map<String, dynamic>> issue(String from, {bool force = false}) {
    final running = _inflight;
    if (running != null) {
      _log(from, true);
      return running;
    }
    final at = _lastAt;
    if (!force &&
        _last != null &&
        at != null &&
        DateTime.now().difference(at) < reuseWindow) {
      _log(from, true);
      return Future.value(_last);
    }
    _log(from, false);
    final f = _call(from).whenComplete(() => _inflight = null);
    _inflight = f;
    return f;
  }

  static Future<Map<String, dynamic>> _call(String from) async {
    final raw = await _channel.invokeMethod<Object?>('accountAction', {
      'action': 'link',
      'from': from,
    });
    final res = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    if (res['ok'] == true && (res['blob']?.toString() ?? '').isNotEmpty) {
      _last = res;
      _lastAt = DateTime.now();
    } else {
      reset();
    }
    return res;
  }

  static void _log(String from, bool reused) {
    trail.add(LinkTokenCall(DateTime.now(), from, reused));
    if (trail.length > 50) trail.removeAt(0);
  }
}
