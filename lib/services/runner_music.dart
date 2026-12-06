import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Looping background music for the 3D runner. One asset, one player.
/// Every call swallows errors: music is additive and must never break the
/// game (plugin-less tests included).
class RunnerMusic {
  RunnerMusic();

  static const asset = 'sounds/runner_bgm_loop.ogg';
  static const mutedKey = 'runner_music_muted_v1';

  /// Under the game sounds (they play at 1.0 on a separate player).
  static const volume = 0.45;

  AudioPlayer? _player;
  bool muted = false;
  bool _wanted = false;
  bool _started = false;

  Future<void> loadMuted() async {
    try {
      final p = await SharedPreferences.getInstance();
      muted = p.getBool(mutedKey) ?? false;
    } catch (_) {}
  }

  AudioPlayer? _ensure() {
    try {
      return _player ??= AudioPlayer()
        ..setReleaseMode(ReleaseMode.loop)
        ..setVolume(volume);
    } catch (_) {
      return null;
    }
  }

  /// Starts (or resumes) the loop unless muted.
  Future<void> start() async {
    _wanted = true;
    if (muted) return;
    final p = _ensure();
    if (p == null) return;
    try {
      if (_started) {
        await p.resume();
      } else {
        _started = true;
        await p.play(AssetSource(asset), volume: volume);
      }
    } catch (_) {}
  }

  /// Pauses without losing the position (app background, game over).
  Future<void> pause() async {
    _wanted = false;
    try {
      await _player?.pause();
    } catch (_) {}
  }

  Future<void> setMuted(bool value) async {
    muted = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(mutedKey, value);
    } catch (_) {}
    if (value) {
      try {
        await _player?.pause();
      } catch (_) {}
    } else if (_wanted) {
      await start();
    }
  }

  Future<void> dispose() async {
    _wanted = false;
    final p = _player;
    _player = null;
    try {
      await p?.stop();
      await p?.dispose();
    } catch (_) {}
  }
}
