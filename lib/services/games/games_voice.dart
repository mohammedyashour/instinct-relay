import 'package:flutter/services.dart';

/// Voice for game announcements (Bingo caller). Goes through the app's own
/// voice chain on the native side (offline voice first, never cloud when
/// offline). If the native handler is missing (older build), calls are
/// dropped silently and the game simply plays mute - honest, never a crash.
class GamesVoice {
  GamesVoice({this.enabled = true});

  static const _channel = MethodChannel('com.instinct.relay/app');

  bool enabled;

  /// Speak [text] as the game caller, in the requested [locale]
  /// (Bingo numbers are called in English). Returns true if the native
  /// side accepted it.
  Future<bool> say(String text, {String locale = 'en-US'}) async {
    if (!enabled) return false;
    try {
      await _channel.invokeMethod<void>('speakText', {
        'text': text,
        'locale': locale,
      });
      return true;
    } on MissingPluginException {
      return false; // older native build without speakText: play mute
    } on PlatformException {
      return false;
    }
  }
}
