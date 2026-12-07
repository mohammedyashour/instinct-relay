import 'package:audioplayers/audioplayers.dart';

import 'box_sequence.dart';

/// Where box cues go. Tests pass a recording sink; the app uses [BoxSounds].
abstract class BoxSoundSink {
  void play(BoxCue cue);
  void stopLoop();
  void dispose();
}

/// Plays box cues from assets/sounds. Never throws: sound is additive, and
/// plugin-less environments (widget tests) reject the platform calls.
class BoxSounds implements BoxSoundSink {
  BoxSounds();
  AudioPlayer? _loop;
  final List<AudioPlayer> _shots = [];

  @override
  void play(BoxCue cue) {
    try {
      if (cue == BoxCue.rattle) {
        _loop ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
        _loop!.play(AssetSource(cue.asset)).catchError((_) {});
        return;
      }
      final p = AudioPlayer()..setReleaseMode(ReleaseMode.release);
      _shots.add(p);
      p.play(AssetSource(cue.asset)).catchError((_) {});
    } catch (_) {}
  }

  @override
  void stopLoop() {
    try {
      _loop?.stop().catchError((_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      _loop?.dispose().catchError((_) {});
      for (final p in _shots) {
        p.dispose().catchError((_) {});
      }
    } catch (_) {}
    _shots.clear();
  }
}
