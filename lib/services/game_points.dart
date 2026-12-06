import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local, persistent game points. Offline only, no server. Winning against
/// the on-device models earns points; the balance shows in the games lobby.
/// Later these can grow into levels, badges, or theme unlocks.
class GamePoints extends ChangeNotifier {
  /// The one app-wide instance (lobby, pet page, shop).
  static final GamePoints shared = GamePoints();

  static const _kTotal = 'games_points_total_v1';
  static const _kWins = 'games_wins_v1';
  static const _kLifetime = 'games_points_lifetime_v1';
  static const _kAbsorbedRemote = 'games_points_absorbed_remote_v1';

  int total = 0;

  /// Total points ever earned; spending never lowers it. Basis of the
  /// Phoenix level, so game points advance it like habit/prayer points.
  int lifetime = 0;

  /// High-water mark of dashboard (habit/prayer) points already absorbed.
  int _absorbedRemote = 0;

  /// Optional cloud-sync hook (wired by WalletSyncBridge once Backend ships
  /// the channel endpoints); null means local-only.
  void Function()? onWalletChanged;

  /// Win counts per key like 'xo:easy' or 'bingo:2'.
  final Map<String, int> wins = {};

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    total = p.getInt(_kTotal) ?? 0;
    lifetime = p.getInt(_kLifetime) ?? 0;
    _absorbedRemote = p.getInt(_kAbsorbedRemote) ?? 0;
    // Migration: installs from before the unified wallet have no lifetime.
    if (lifetime < total) lifetime = total;
    for (final e in p.getStringList(_kWins) ?? const <String>[]) {
      final i = e.lastIndexOf(':');
      if (i <= 0) continue;
      wins[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
    }
    _loaded = true;
    // TEST BUILD ONLY (spike v180): one-time 5000-coin test grant the user
    // asked for to try the dance coin unlock. Not for main/release.
    if (!(p.getBool('test_grant_5000_v180') ?? false)) {
      total += 5000;
      lifetime += 5000;
      await p.setBool('test_grant_5000_v180', true);
      await _save();
      onWalletChanged?.call();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kTotal, total);
    await p.setInt(_kLifetime, lifetime);
    await p.setInt(_kAbsorbedRemote, _absorbedRemote);
    await p.setStringList(_kWins, [
      for (final e in wins.entries) '${e.key}:${e.value}',
    ]);
  }

  /// Spend [points] on a shop purchase. False when the balance is short.
  Future<bool> spend(int points) async {
    await load();
    if (total < points) return false;
    total -= points;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
    return true;
  }

  /// Grant [points] without recording a win (shop chest rewards).
  Future<void> grant(int points) async {
    await load();
    total += points;
    lifetime += points;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
  }

  /// Award [points] for a win (or draw) and record it under [key].
  Future<void> award(int points, String key) async {
    await load();
    total += points;
    lifetime += points;
    wins[key] = (wins[key] ?? 0) + 1;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
  }

  /// Absorbs habit/prayer points reported by the native dashboard into the
  /// shared wallet. The high-water mark guarantees every remote point is
  /// granted exactly once, across refreshes and app restarts.
  Future<void> adoptRemotePoints(int remotePoints) async {
    await load();
    if (remotePoints <= _absorbedRemote) return;
    final delta = remotePoints - _absorbedRemote;
    _absorbedRemote = remotePoints;
    total += delta;
    lifetime += delta;
    notifyListeners();
    await _save();
    onWalletChanged?.call();
  }

  /// Applies a server-merged wallet snapshot (each field max-merged by the
  /// relay server). Local values never decrease.
  Future<void> adoptMerged(Map<String, int> merged) async {
    await load();
    // The server returns the authoritative wallet (lifetime and spent only grow
    // there), so the total may also go DOWN when another phone spent points.
    final t = merged['total'] ?? total;
    final l = merged['lifetime'] ?? lifetime;
    if (t == total && l == lifetime) return;
    total = t;
    lifetime = l;
    notifyListeners();
    await _save();
  }

  int winsOf(String key) => wins[key] ?? 0;

  /// Test hook: forgets everything so the next [load] re-reads prefs.
  @visibleForTesting
  void debugReset() {
    total = 0;
    lifetime = 0;
    _absorbedRemote = 0;
    wins.clear();
    _loaded = false;
  }
}

/// XO points by difficulty. Hard is local minimax: beating it is a real win.
const kXoWinPoints = {'easy': 10, 'medium': 25, 'hard': 50};
const kXoDrawPoints = 5;

/// Bingo points scale with the number of AI players beaten.
int kBingoWinPoints(int aiPlayers) => switch (aiPlayers) {
  1 => 30,
  2 => 50,
  _ => 75,
};

/// Word/quiz games (chunk 38).
const kHangmanWinPoints = 15;
const kTriviaCorrectPoints = 5;
const kRiddlePoints = 10;
const kChainWordPoints = 2;
const kChainRoundPoints = 15;
const kTwentyQWinPoints = 20;
const kRpsMatchPoints = 5;

/// ضاما points by difficulty (local alpha-beta engine, depth 1/3/5).
const kDamaWinPoints = {'easy': 20, 'medium': 40, 'hard': 70};

/// Chess points by difficulty (local alpha-beta engine, depth 1/3/5).
const kChessWinPoints = {'easy': 30, 'medium': 60, 'hard': 100};
const kChessDrawPoints = 15;
