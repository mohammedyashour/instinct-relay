import 'package:audioplayers/audioplayers.dart';

/// Short game sound effects, one identity per game. All assets are tiny WAVs
/// synthesized offline (no downloads, no cost) under assets/sounds/.
/// Fire-and-forget with full error swallowing: sound is purely additive and
/// must never break a game (plugin-less tests included).
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  /// Sound key → asset path (relative to assets/).
  static const Map<String, String> assets = {
    // Shared result stingers.
    'win': 'sounds/sfx_win.wav',
    'loss': 'sounds/sfx_loss.wav',
    'draw': 'sounds/sfx_draw.wav',
    // XO.
    'xo_tap': 'sounds/sfx_xo_tap.wav',
    // Chess.
    'chess_move': 'sounds/sfx_chess_move.wav',
    'chess_capture': 'sounds/sfx_chess_capture.wav',
    // Bingo.
    'bingo_daub': 'sounds/sfx_bingo_daub.wav',
    'bingo_line': 'sounds/sfx_bingo_line.wav',
    // Memory.
    'mem_flip': 'sounds/sfx_mem_flip.wav',
    'mem_match': 'sounds/sfx_mem_match.wav',
    'mem_mismatch': 'sounds/sfx_mem_mismatch.wav',
    // Penalty shootout
    'pen_kick': 'sounds/pen_kick.wav',
    'pen_swish': 'sounds/pen_swish.wav',
    'pen_aww': 'sounds/pen_aww.wav',
    'pen_cheer': 'sounds/pen_cheer.wav',
    'pen_whistle': 'sounds/pen_whistle.wav',
    // Treasure island
    'tr_dig': 'sounds/tr_dig.wav',
    'tr_jingle': 'sounds/tr_jingle.wav',
    'tr_squeak': 'sounds/tr_squeak.wav',
    // Ship battle
    'nv_cannon': 'sounds/sb_cannon.wav',
    'nv_splash': 'sounds/sb_splash.wav',
    'nv_hit': 'sounds/sb_woodcrack.wav',
    'nv_creak': 'sounds/sb_creak.wav',
    'nv_ambience': 'sounds/sb_ocean_loop.wav',
    'nv_sink': 'sounds/nv_sink.wav',
  };

  final AudioPlayer _player = AudioPlayer()
    ..setPlayerMode(PlayerMode.lowLatency);

  /// Master toggle; when false every [play] is a no-op.
  bool enabled = true;

  static bool hasSound(String key) => assets.containsKey(key);

  /// Plays [key] once, interrupting the previous effect. Unknown keys and
  /// plugin-less environments stay silent.
  void play(String key) {
    if (!enabled) return;
    final asset = assets[key];
    if (asset == null) return;
    _player.stop().catchError((_) {});
    _player.play(AssetSource(asset)).catchError((_) {});
  }

  // Dedicated looping player for ambience, so a loop is never cut by [play].
  AudioPlayer? _loop;
  String? _loopKey;

  /// Starts [key] as a seamless loop on its own player. Calling it again with
  /// the same key keeps the running loop; a different key replaces it.
  void loop(String key) {
    if (!enabled) return;
    final asset = assets[key];
    if (asset == null) return;
    if (_loopKey == key && _loop != null) return;
    try {
      final p = _loop ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      _loopKey = key;
      p.setVolume(0.5).catchError((_) {});
      p.stop().catchError((_) {});
      p.play(AssetSource(asset)).catchError((_) {});
    } catch (_) {}
  }

  /// Stops the ambience loop (call from dispose / on pause).
  void stopLoop() {
    _loopKey = null;
    try {
      _loop?.stop().catchError((_) {});
    } catch (_) {}
  }
}
