import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Looping background music for the 3D runner, one track per stage
/// (forest, snow, rain, desert), crossfaded on stage change. Every call
/// swallows errors: music is additive and must never break the game
/// (plugin-less tests included).
class RunnerMusic {
  RunnerMusic();

  /// Index = stage % 4, same order as the runner's stage palettes.
  static const tracks = <String>[
    'sounds/runner_bgm_loop.ogg', // forest
    'sounds/runner_bgm_snow.ogg',
    'sounds/runner_bgm_rain.ogg',
    'sounds/runner_bgm_desert.ogg',
  ];
  static const mutedKey = 'runner_music_muted_v1';

  /// Under the game sounds (they play at 1.0 on a separate player).
  static const volume = 0.45;
  static const fade = Duration(milliseconds: 1500);

  static String trackFor(int stage) => tracks[stage % tracks.length];

  AudioPlayer? _active;
  String? _track;
  bool muted = false;
  bool _wanted = false;
  Timer? _fadeTimer;

  Future<void> loadMuted() async {
    try {
      final p = await SharedPreferences.getInstance();
      muted = p.getBool(mutedKey) ?? false;
    } catch (_) {}
  }

  AudioPlayer? _newPlayer() {
    try {
      return AudioPlayer()..setReleaseMode(ReleaseMode.loop);
    } catch (_) {
      return null;
    }
  }

  /// Starts (or resumes) the loop for [stage] unless muted. A different stage
  /// crossfades into its own track.
  Future<void> start({int stage = 0}) async {
    _wanted = true;
    final want = trackFor(stage);
    if (muted) {
      _track = want;
      return;
    }
    try {
      if (_active != null && _track == want) {
        await _active!.setVolume(volume);
        await _active!.resume();
        return;
      }
      final old = _active;
      final next = _newPlayer();
      if (next == null) return;
      final crossfade = old != null;
      // Only adopt the new player once play() succeeded: a failed start must
      // not leave a dead player that later start() calls "resume" in silence.
      try {
        await next.play(AssetSource(want), volume: crossfade ? 0 : volume);
      } catch (e) {
        debugPrint('RunnerMusic: play($want) failed: $e');
        try {
          await next.dispose();
        } catch (_) {}
        return;
      }
      _active = next;
      _track = want;
      if (crossfade) {
        _crossfade(old, next);
      }
    } catch (e) {
      debugPrint('RunnerMusic: start failed: $e');
    }
  }

  void _crossfade(AudioPlayer old, AudioPlayer next) {
    _fadeTimer?.cancel();
    const step = Duration(milliseconds: 100);
    final steps = fade.inMilliseconds ~/ step.inMilliseconds;
    var i = 0;
    _fadeTimer = Timer.periodic(step, (t) {
      i++;
      final f = (i / steps).clamp(0.0, 1.0);
      try {
        next.setVolume(volume * f);
        old.setVolume(volume * (1 - f));
      } catch (_) {}
      if (i >= steps) {
        t.cancel();
        old.stop().catchError((_) {});
        old.dispose().catchError((_) {});
      }
    });
  }

  /// Pauses without losing the position (app background, game over).
  Future<void> pause() async {
    _wanted = false;
    try {
      await _active?.pause();
    } catch (_) {}
  }

  Future<void> setMuted(bool value, {int stage = 0}) async {
    muted = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(mutedKey, value);
    } catch (_) {}
    if (value) {
      try {
        await _active?.pause();
      } catch (_) {}
    } else if (_wanted) {
      await start(stage: stage);
    }
  }

  Future<void> dispose() async {
    _wanted = false;
    _fadeTimer?.cancel();
    final p = _active;
    _active = null;
    try {
      await p?.stop();
      await p?.dispose();
    } catch (_) {}
  }
}
