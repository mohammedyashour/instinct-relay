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

  static Future<void> openAppSettings() => _channel.invokeMethod<void>('openAppSettings');

  static Future<void> openAssistant() =>
      _channel.invokeMethod<void>('openAssistant');

  static Future<void> requestPermissions() =>
      _channel.invokeMethod<void>('requestPermissions');

  static Future<void> batterySettings() =>
      _channel.invokeMethod<void>('batterySettings');

  /// Screen a tapped notification asked for (taken once), or null.
  static Future<String?> takeRoute() => _channel.invokeMethod<String>('takeRoute');

  static Future<void> clearLogs() => _channel.invokeMethod<void>('clearLog');

  static Future<void> clearMemory() =>
      _channel.invokeMethod<void>('clearMemory');

  static Future<Map<String, dynamic>> reminderHealth() async =>
      _map(await _channel.invokeMethod<Object?>('reminderHealth'));

  static Future<bool> reminderTestAlert() async =>
      (await _channel.invokeMethod<bool>('reminderTestAlert')) ?? false;

  static Future<bool> reminderHealthSettings(String kind) async =>
      (await _channel.invokeMethod<bool>('reminderHealthSettings', {
        'kind': kind,
      })) ?? false;

  static Future<void> clearFinishedReminders() =>
      _channel.invokeMethod<void>('clearFinishedReminders');

  static Future<Object?> memory() => _channel.invokeMethod<Object?>('memory');

  static Future<String> quranAudioNetwork() async =>
      (await _channel.invokeMethod<String>('quranAudioNetwork')) ?? 'unknown';

  static Future<int?> quranAudioFreeBytes() =>
      _channel.invokeMethod<int>('quranAudioFreeBytes');

  static Future<String> filesDir() async =>
      (await _channel.invokeMethod<String>('filesDir')) ?? '';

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

  // ---------- Models & Offline AI ----------
  static Future<Map<String, dynamic>> modelsState() async =>
      _map(await _channel.invokeMethod<Object?>('modelsState'));

  /// accepted: pass true only after the user saw the licence dialog (big chat models answer 'licence_required' otherwise).
  static Future<String> modelAction(String action, String key, {bool accepted = false}) async =>
      (await _channel.invokeMethod<String>('modelAction', {
        'action': action,
        'key': key,
        if (accepted) 'accepted': true,
      })) ??
      '';

  static Future<void> openModels() => _channel.invokeMethod<void>('openModels');

  static Future<void> openOfflineChat() =>
      _channel.invokeMethod<void>('openOfflineChat');

  // ---------- Phoenix Siri-like Assistant ----------
  static Future<Map<String, dynamic>> phoenixState() async =>
      _map(await _channel.invokeMethod<Object?>('phoenixState'));

  static Future<bool> phoenixAskVoice() async =>
      (await _channel.invokeMethod<bool>('phoenixAskVoice')) ?? false;

  static Future<Map<String, dynamic>> phoenixAskText(
    String text, {
    bool speak = true,
  }) async => _map(
    await _channel.invokeMethod<Object?>('phoenixAskText', {
      'text': text,
      'speak': speak,
    }),
  );

  static Future<void> phoenixConfirm(bool yes) =>
      _channel.invokeMethod<void>('phoenixConfirm', {'yes': yes});

  static Future<void> phoenixStop() =>
      _channel.invokeMethod<void>('phoenixStop');

  static Future<bool> phoenixToggleListen(bool enabled) async =>
      (await _channel.invokeMethod<bool>('phoenixToggleListen', {
        'enabled': enabled,
      })) ??
      false;

  static Future<void> phoenixSaveConfig(Map<String, Object> config) =>
      _channel.invokeMethod<void>('phoenixSaveConfig', config);

  static Future<void> openPhoenixScreen() =>
      _channel.invokeMethod<void>('openPhoenixScreen');

  static Future<bool> getMirror() async =>
      (await _channel.invokeMethod<bool>('getMirror')) ?? false;

  static Future<void> setMirror(bool on) =>
      _channel.invokeMethod<void>('setMirror', {'on': on});

  /// Opens the picker and describes the chosen image with the offline vision model. Returns {ok, text|error, model}.
  static Future<Map<String, dynamic>> pickAndDescribe(String prompt) async {
    final r = await _channel.invokeMethod<Object?>('pickAndDescribe', {'prompt': prompt});
    return r is Map ? Map<String, dynamic>.from(r) : {'ok': false, 'error': 'لا يوجد رد'};
  }

  /// ONLINE image generation (needs internet). Returns {ok, path|error, left}.
  static Future<Map<String, dynamic>> generateImage(String prompt) async {
    final r = await _channel.invokeMethod<Object?>('generateImage', {'prompt': prompt});
    return r is Map ? Map<String, dynamic>.from(r) : {'ok': false, 'error': 'لا يوجد رد'};
  }

  static Future<bool> saveGeneratedImage(String path) async =>
      (await _channel.invokeMethod<bool>('saveGeneratedImage', {'path': path})) ?? false;

  static Future<void> setVisionMode(String mode) =>
      _channel.invokeMethod<void>('setVisionMode', {'mode': mode});

  static Future<void> visionCancel() => _channel.invokeMethod<void>('visionCancel');

  static Future<String> linkState() async =>
      (await _channel.invokeMethod<String>('linkState')) ?? 'none';
  static Future<bool> bootPending() async =>
      (await _channel.invokeMethod<bool>('bootPending')) ?? false;

  static Future<Map<String, dynamic>> askNotifications() async =>
      Map<String, dynamic>.from(
        await _channel.invokeMethod<Map>('askNotifications') ?? {},
      );

  static Future<void> openBatterySettings() =>
      _channel.invokeMethod<void>('openBatterySettings');

  static Future<void> openPhoenixSettings() =>
      _channel.invokeMethod<void>('openPhoenixSettings');

  // ---------- Auth & Account ----------
  /// Points wallet sync. The server max-merges total and lifetime per account.
  /// Returns {ok:true,total,lifetime,updatedAt} or {ok:false,reason:'account_required'|'offline'|'error'}.
  static Future<Map<String, dynamic>> pointsWalletSync(
    int total,
    int lifetime,
    int updatedAt, {
    int? coinsEarned,
    int? coinsSpent,
    String? wardrobe,
  }) async {
    try {
      return _map(
        await _channel.invokeMethod<Object?>('pointsWalletSync', {
          'total': total,
          'lifetime': lifetime,
          'updatedAt': updatedAt,
          if (coinsEarned != null) 'coinsEarned': coinsEarned,
          if (coinsSpent != null) 'coinsSpent': coinsSpent,
          if (wardrobe != null) 'wardrobe': wardrobe,
        }),
      );
    } catch (_) {
      return {'ok': false, 'reason': 'offline'};
    }
  }

  static Future<Map<String, dynamic>> authState() async =>
      _map(await _channel.invokeMethod<Object?>('authState'));

  static Future<Map<String, dynamic>> authSignInGoogle({
    String mode = 'bind',
  }) async => _map(
    await _channel.invokeMethod<Object?>('authSignInGoogle', {'mode': mode}),
  );

  static Future<Map<String, dynamic>> authSignInEmail(
    String email,
    String password, {
    String mode = 'bind',
  }) async => _map(
    await _channel.invokeMethod<Object?>('authSignInEmail', {
      'email': email,
      'password': password,
      'mode': mode,
    }),
  );

  static Future<Map<String, dynamic>> authSignUpEmail(
    String email,
    String password,
  ) async => _map(
    await _channel.invokeMethod<Object?>('authSignUpEmail', {
      'email': email,
      'password': password,
    }),
  );

  static Future<Map<String, dynamic>> authVerifyAndBind({
    String mode = 'bind',
  }) async => _map(
    await _channel.invokeMethod<Object?>('authVerifyAndBind', {'mode': mode}),
  );

  static Future<Map<String, dynamic>> authResetPassword(String email) async =>
      _map(
        await _channel.invokeMethod<Object?>('authResetPassword', {
          'email': email,
        }),
      );

  static Future<Map<String, dynamic>> authSignOut() async =>
      _map(await _channel.invokeMethod<Object?>('authSignOut'));

  static Future<Map<String, dynamic>> accountAction(String action) async =>
      _map(
        await _channel.invokeMethod<Object?>('accountAction', {
          'action': action,
        }),
      );

  static Future<void> openAuth({String mode = 'bind'}) =>
      _channel.invokeMethod<void>('openAuth', {'mode': mode});

  static Future<void> openAccount() =>
      _channel.invokeMethod<void>('openAccount');

  static Future<Map<String, dynamic>> getProfile() async =>
      _map(await _channel.invokeMethod<Object?>('getProfile'));

  static Future<bool> saveProfile({
    required String name,
    required String country,
    required String birthDate,
    required String religion,
  }) async =>
      (await _channel.invokeMethod<bool>('saveProfile', {
        'name': name,
        'country': country,
        'birthDate': birthDate,
        'religion': religion,
      })) ??
      false;

  static Future<bool> sharePairQrWhatsApp(String blob) async =>
      (await _channel.invokeMethod<bool>('sharePairQrWhatsApp', {
        'blob': blob,
      })) ??
      false;

  static Future<void> openPrayer() => _channel.invokeMethod<void>('openPrayer');

  static Future<void> openSteps() => _channel.invokeMethod<void>('openSteps');

  /// Asks for the Physical activity permission and starts counting. Returns {hasSensor, permitted, steps}.
  static Future<Map<String, dynamic>> requestStepsPermission() async {
    final r = await _channel.invokeMethod<Object?>('requestStepsPermission');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  static Future<Map<String, dynamic>> stepsStatus() async {
    final r = await _channel.invokeMethod<Object?>('stepsStatus');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }


  // ---- Adhan, Fajr alarm and alarm challenges (v126) ----
  static Future<bool> adhanPreview(String voice) async =>
      (await _channel.invokeMethod<bool>('adhanPreview', {'voice': voice})) ?? false;
  static Future<void> adhanStopPreview() =>
      _channel.invokeMethod<void>('adhanStopPreview');
  static Future<Map<String, dynamic>> pickAdhanFile() async {
    final r = await _channel.invokeMethod<Object?>('pickAdhanFile');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Model backup: saves an installed model file where the user chooses. key is 'ai:<id>'. Returns {ok, error?, bytes?, cancelled?}.
  static Future<Map<String, dynamic>> modelExport(String key) async {
    final r = await _channel.invokeMethod<Object?>('modelExport', {'key': key});
    return r is Map ? Map<String, dynamic>.from(r) : {'ok': false};
  }

  /// Model import: picks a file and installs it only if its SHA-256 matches a known model. Returns {ok, id?, label?, already?, error?, cancelled?}.
  static Future<Map<String, dynamic>> modelImport() async {
    final r = await _channel.invokeMethod<Object?>('modelImport');
    return r is Map ? Map<String, dynamic>.from(r) : {'ok': false};
  }

  /// Opens the system share sheet for an installed model file. Returns {ok, error?}.
  static Future<Map<String, dynamic>> modelShare(String key) async {
    final r = await _channel.invokeMethod<Object?>('modelShare', {'key': key});
    return r is Map ? Map<String, dynamic>.from(r) : {'ok': false};
  }

  static Future<Map<String, dynamic>> exactAlarmStatus() async {
    final r = await _channel.invokeMethod<Object?>('exactAlarmStatus');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Why the adhan may be silent or the full screen missing (volume, DND, asset, overlay, full-screen intent).
  static Future<Map<String, dynamic>> adhanDiagnose() async {
    final r = await _channel.invokeMethod<Object?>('adhanDiagnose');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Plays the adhan for ~8 s on the alarm stream (the real adhan path). Raises the alarm volume to 70% if lower, then restores it.
  static Future<bool> adhanPreviewAlarm(String voice) async =>
      (await _channel.invokeMethod<Object?>('adhanPreviewAlarm', {'voice': voice})) == true;

  /// {fullScreenIntent, overlays, xiaomi, ok}
  static Future<Map<String, dynamic>> alarmScreenState() async {
    final r = await _channel.invokeMethod<Object?>('alarmScreenState');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Opens the settings screen that grants full-screen / overlay for the alarm screen.
  static Future<Map<String, dynamic>> alarmScreenFix() async {
    final r = await _channel.invokeMethod<Object?>('openAlarmScreenFix');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  static Future<void> requestExactAlarm() =>
      _channel.invokeMethod<void>('requestExactAlarm');
  static Future<Map<String, dynamic>> nextAlarms() async {
    final r = await _channel.invokeMethod<Object?>('nextAlarms');
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  static Future<void> testChallengeAlarm() =>
      _channel.invokeMethod<void>('testChallengeAlarm');

  static Future<void> openDeliveryCheck() =>
      _channel.invokeMethod<void>('openDeliveryCheck');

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
