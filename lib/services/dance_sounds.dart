import 'package:audioplayers/audioplayers.dart';

/// Short synthesized sound effects for Fanak's studio dances.
///
/// Assets are plain WAV files generated offline (no downloads, no cost)
/// under `assets/sounds/`. Playback is keyed by the dance's string id
/// (see `FanakDanceMeta.id`) so the mascot widget stays free of imports
/// from this service.
class DanceSounds {
  DanceSounds._();
  static final DanceSounds instance = DanceSounds._();

  /// Dance id → asset path (relative to `assets/`).
  static const Map<String, String> assets = {
    'happyBounce': 'sounds/dance_happy_bounce.wav',
    'wave': 'sounds/dance_wave.wav',
    'dabke': 'sounds/dance_dabke.wav',
    'groove': 'sounds/dance_groove.wav',
    'victory': 'sounds/dance_victory.wav',
    'spin': 'sounds/dance_spin.wav',
    'backflip': 'sounds/dance_backflip.wav',
  };

  final AudioPlayer _player = AudioPlayer()
    ..setPlayerMode(PlayerMode.lowLatency);

  /// Master toggle; when false every [playFor] call is a no-op.
  bool enabled = true;

  /// True when [danceId] has a sound effect.
  static bool hasSound(String danceId) => assets.containsKey(danceId);

  /// Plays the effect for [danceId] once, interrupting any current one.
  /// Unknown or idle dances stay silent.
  void playFor(String danceId) {
    if (!enabled) return;
    final asset = assets[danceId];
    if (asset == null) return;
    // Plugin-less environments (widget tests) reject the platform calls;
    // swallow those so sound is purely additive.
    _player.stop().catchError((_) {});
    _player.play(AssetSource(asset)).catchError((_) {});
  }
}
