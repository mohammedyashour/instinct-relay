import 'package:flutter/services.dart';

/// Bridge to the native Android services (`FlutterBridgeActivity`).
class RelayApi {
  static const _channel = MethodChannel('com.instinct.relay/app');

  static Future<Map<String, dynamic>> dashboard() async =>
      _map(await _channel.invokeMethod<Object?>('dashboard'));

  static Future<List<Map<String, dynamic>>> collection(String key) async =>
      _list(await _channel.invokeMethod<Object?>('collection', {'key': key}));

  static Future<bool> preference(String key, Object value) async =>
      (await _channel.invokeMethod<bool>('setPreference', {
        'key': key,
        'value': value,
      })) ??
      false;

  static Future<bool> send(String text) async =>
      (await _channel.invokeMethod<bool>('sendChat', {'text': text})) ?? false;

  static Future<bool> toggleService() async =>
      (await _channel.invokeMethod<bool>('toggleService')) ?? false;

  static Future<void> alarm() => _channel.invokeMethod<void>('alarm');

  static Future<void> say(String text) =>
      _channel.invokeMethod<void>('say', {'text': text});

  static Future<void> stopAll() => _channel.invokeMethod<void>('stopAll');

  static Future<void> openAssistant() =>
      _channel.invokeMethod<void>('openAssistant');

  static Future<void> requestPermissions() =>
      _channel.invokeMethod<void>('requestPermissions');

  static Future<void> batterySettings() =>
      _channel.invokeMethod<void>('batterySettings');

  static Future<void> clearLogs() => _channel.invokeMethod<void>('clearLog');

  static Future<void> clearMemory() =>
      _channel.invokeMethod<void>('clearMemory');

  static Future<void> clearFinishedReminders() =>
      _channel.invokeMethod<void>('clearFinishedReminders');

  static Future<Object?> memory() => _channel.invokeMethod<Object?>('memory');

  static Future<Map<String, dynamic>> systemInfo() async =>
      _map(await _channel.invokeMethod<Object?>('systemInfo'));

  static Future<bool> screenMode(bool enabled) async =>
      (await _channel.invokeMethod<bool>('screenMode', {'enabled': enabled})) ??
      false;

  static Future<bool> whatsapp(String text) async =>
      (await _channel.invokeMethod<bool>('openWhatsApp', {'text': text})) ??
      false;

  static Future<Object?> exportBackup(String password) =>
      _channel.invokeMethod<Object?>('exportBackup', {'password': password});

  static Future<Object?> importBackup(String password) =>
      _channel.invokeMethod<Object?>('importBackup', {'password': password});

  static Future<void> saveCollection(
    String key,
    List<Map<String, dynamic>> items,
  ) => _channel.invokeMethod<void>('saveCollection', {
    'key': key,
    'items': items,
  });

  static Future<Map<String, dynamic>> setHabit(String key, int state) async =>
      _map(
        await _channel.invokeMethod<Object?>('setHabit', {
          'key': key,
          'state': state,
        }),
      );

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<Map<String, dynamic>> _list(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : <Map<String, dynamic>>[];
}

String formatDateArabic(int millis) {
  if (millis <= 0) return 'الآن';
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diff = target.difference(today).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'غداً';
  if (diff == -1) return 'أمس';
  return '${date.day}/${date.month}/${date.year}';
}

String formatClock(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

int closestChoiceIndex(Object? value, List<num> choices) {
  final number = value is num ? value : choices.first;
  var best = 0;
  for (var i = 1; i < choices.length; i++) {
    if ((choices[i] - number).abs() < (choices[best] - number).abs()) {
      best = i;
    }
  }
  return best;
}
