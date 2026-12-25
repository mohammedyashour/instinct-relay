import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Penalty shootout ("ضربات الجزاء"): pure rules, AI and payouts.
/// Games pay COINS (never Phoenix points). Every number marked PLACEHOLDER is
/// an economy/tuning value to be tuned with the user after the first try.

enum PenaltyDifficulty { easy, medium, hard }

/// Goal split into 3 columns x 2 rows: zone = row * 3 + col
/// (row 0 = high, 1 = low; col 0 = left, 1 = centre, 2 = right).
const kPenaltyZones = 6;
int zoneOf(int col, int row) => row * 3 + col;
int zoneCol(int z) => z % 3;
int zoneRow(int z) => z ~/ 3;

/// Tuning (PLACEHOLDER values).
abstract final class PenaltyConfig {
  /// Keeper dives the right way with this chance (spec: ~40/60/75%).
  static const keeperSaveChance = {
    PenaltyDifficulty.easy: 0.40,
    PenaltyDifficulty.medium: 0.60,
    PenaltyDifficulty.hard: 0.75,
  };

  /// Soft assist from the recent win rate: a struggling player (win rate
  /// under 50%) gets a keeper up to 0.10 weaker. The keeper is NEVER better
  /// than its own difficulty value (each level is capped at itself).
  static const maxWinRateAssist = 0.10;

  /// Player power is 0..[maxPower] (see the page's flick mapping). There is
  /// no over-the-bar zone for the player; a hard high flick may hit the post.
  static const maxPower = 0.9;
  static const postPower = 0.8;
  static const postChanceInHighCorner = 0.20;

  /// AI shooter "power" at/above this is a wild shot over the bar (AI only).
  static const overBarPower = 0.97;

  /// The AI shooter's own error rates by difficulty (aim miss / post).
  static const aiMissChance = {
    PenaltyDifficulty.easy: 0.24,
    PenaltyDifficulty.medium: 0.28,
    PenaltyDifficulty.hard: 0.30,
  };
  static const aiPostChance = 0.04;

  /// How often the AI's run-up lean (the telegraph) points at the real side.
  static const telegraphReliability = {
    PenaltyDifficulty.easy: 0.80,
    PenaltyDifficulty.medium: 0.75,
    PenaltyDifficulty.hard: 0.70,
  };

  static const roundsPerSide = 5;

  /// Coins per win by difficulty (PLACEHOLDER), draw = half, loss = 0.
  static const winCoins = {
    PenaltyDifficulty.easy: 15,
    PenaltyDifficulty.medium: 30,
    PenaltyDifficulty.hard: 50,
  };
  static const perfectMultiplier = 2; // 5/5 scored and won

  /// Golden match: the first match of each local day (PLACEHOLDER, flagged).
  static const goldenEnabled = true;
  static const recentGames = 10;
}

/// Flick length -> power. A flick of 0.2 of the field height or less is a
/// soft ground shot (0); 0.6 or more is the hardest (0.9 = [maxPower]).
/// Longer flicks never go over the bar. (Length decides power, not speed.)
double flickPower(double length, double fieldHeight) {
  final f = length / fieldHeight;
  return ((f - 0.2) / 0.4).clamp(0.0, 1.0) * PenaltyConfig.maxPower;
}

enum ShotResult { goal, save, post, miss }

class Shot {
  const Shot({required this.zone, required this.power, this.tellCol});

  /// AI shots only: the column the run-up leans to (the player's clue before
  /// diving). Right with [PenaltyConfig.telegraphReliability].
  final int? tellCol;

  /// 0..5 (see [zoneOf]).
  final int zone;

  /// 0..1 swipe power.
  final double power;
}

/// Pure resolution of one kick. [diveZone] is where the keeper went (null =
/// keeper did not move). [roll] in [0,1) decides post/over-the-bar luck.
ShotResult resolveShot(Shot s, int? diveZone, double roll) {
  if (s.power >= PenaltyConfig.overBarPower) return ShotResult.miss;
  if (s.power >= PenaltyConfig.postPower &&
      zoneRow(s.zone) == 0 &&
      zoneCol(s.zone) != 1 &&
      roll < PenaltyConfig.postChanceInHighCorner) {
    return ShotResult.post;
  }
  if (diveZone != null && diveZone == s.zone) return ShotResult.save;
  return ShotResult.goal;
}

/// Effective chance the keeper picks the right zone. Never above the
/// difficulty's own value; a struggling player gets a weaker keeper.
double keeperSaveChance(PenaltyDifficulty d, {double winRate = 0.5}) {
  final base = PenaltyConfig.keeperSaveChance[d]!;
  final assist =
      PenaltyConfig.maxWinRateAssist * ((0.5 - winRate) * 2).clamp(0.0, 1.0);
  return base - assist;
}

/// Where the AI keeper dives. A correct read picks the shot zone, otherwise a
/// different zone. [r1] decides read vs miss, [r2] picks the wrong zone.
int keeperDive(
  Shot s,
  PenaltyDifficulty d,
  double winRate,
  double r1,
  double r2,
) {
  final c = keeperSaveChance(d, winRate: winRate);
  if (r1 < c) return s.zone;
  final others = [
    for (var z = 0; z < kPenaltyZones; z++)
      if (z != s.zone) z,
  ];
  var i = (r2 * others.length).floor();
  if (i >= others.length) i = others.length - 1;
  return others[i];
}

/// The AI shooter picks a zone (and power). Hard avoids the zones the player
/// dived to most often. [habit] = how often the player dived to each zone.
Shot aiShot(PenaltyDifficulty d, List<int> habit, Random rng) {
  var zone = rng.nextInt(kPenaltyZones);
  if (d != PenaltyDifficulty.easy && habit.length == kPenaltyZones) {
    final worst = habit.reduce(max);
    if (worst > 0 && habit[zone] == worst && rng.nextDouble() < 0.7) {
      zone = (zone + 1 + rng.nextInt(kPenaltyZones - 1)) % kPenaltyZones;
    }
  }
  final miss = PenaltyConfig.aiMissChance[d]!;
  final roll = rng.nextDouble();
  final power = roll < miss
      ? 1.0
      : roll < miss + PenaltyConfig.aiPostChance
      ? 0.85
      : 0.55 + rng.nextDouble() * 0.25;
  final col = zoneCol(zone);
  var tell = col;
  if (rng.nextDouble() >= PenaltyConfig.telegraphReliability[d]!) {
    tell = (col + 1 + rng.nextInt(2)) % 3;
  }
  return Shot(zone: zone, power: power, tellCol: tell);
}

enum PenaltyRole { player, keeper }

/// Best-of-5 shootout state. The player shoots first, roles alternate.
class PenaltyMatch {
  final List<bool> playerKicks = [];
  final List<bool> aiKicks = [];

  int get playerGoals => playerKicks.where((g) => g).length;
  int get aiGoals => aiKicks.where((g) => g).length;
  int get rounds => playerKicks.length;

  /// Whose kick comes next: player when both sides have taken equal kicks.
  PenaltyRole get nextRole => playerKicks.length <= aiKicks.length
      ? PenaltyRole.player
      : PenaltyRole.keeper;

  /// Round index (0-based pair) of the next kick.
  int get nextRound =>
      nextRole == PenaltyRole.player ? playerKicks.length : aiKicks.length;

  /// All 5 rounds are always played (spec: most goals after 5 rounds wins),
  /// so a perfect 5/5 is reachable. A tie goes to sudden death, decided after
  /// an equal number of kicks each.
  bool get isOver {
    final n = PenaltyConfig.roundsPerSide;
    final p = playerKicks.length, a = aiKicks.length;
    if (p < n || a < n) return false;
    return p == a && playerGoals != aiGoals;
  }

  bool get suddenDeath =>
      playerKicks.length >= PenaltyConfig.roundsPerSide &&
      aiKicks.length >= PenaltyConfig.roundsPerSide;

  void record(PenaltyRole role, bool scored) {
    if (isOver) return;
    (role == PenaltyRole.player ? playerKicks : aiKicks).add(scored);
  }

  bool get playerWon => isOver && playerGoals > aiGoals;

  /// 5/5 kicks scored by the player in a won match.
  bool get perfect =>
      playerWon &&
      playerKicks.length >= PenaltyConfig.roundsPerSide &&
      playerKicks.take(PenaltyConfig.roundsPerSide).every((g) => g);
}

/// Shootouts have no draw (sudden death), but the payout table keeps a draw
/// entry (half of a win) for an abandoned-after-tie edge that never happens
/// today. Loss pays 0.
int penaltyCoins(PenaltyDifficulty d, PenaltyMatch m) {
  if (!m.isOver || !m.playerWon) return 0;
  final base = PenaltyConfig.winCoins[d]!;
  return m.perfect ? base * PenaltyConfig.perfectMultiplier : base;
}

/// Suggested difficulty from the recent win rate (the player still picks).
PenaltyDifficulty suggestDifficulty(List<bool> recent) {
  if (recent.length < 3) return PenaltyDifficulty.easy;
  final r = recent.where((w) => w).length / recent.length;
  if (r >= 0.7) return PenaltyDifficulty.hard;
  if (r >= 0.4) return PenaltyDifficulty.medium;
  return PenaltyDifficulty.easy;
}

double winRateOf(List<bool> recent) =>
    recent.isEmpty ? 0.5 : recent.where((w) => w).length / recent.length;

String _dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Local persistent stats: recent results, streaks, golden-match day.
class PenaltyStats {
  PenaltyStats._(this._p);
  static const _kRecent = 'penalty_recent_v1';
  static const _kBest = 'penalty_best_streak_v1';
  static const _kStreak = 'penalty_streak_v1';
  static const _kGolden = 'penalty_golden_day_v1';
  static const _kDays = 'penalty_play_days_v1';

  final SharedPreferences _p;

  static Future<PenaltyStats> load() async =>
      PenaltyStats._(await SharedPreferences.getInstance());

  List<bool> get recent => [
    for (final c in (_p.getString(_kRecent) ?? '').split(''))
      if (c == 'W' || c == 'L') c == 'W',
  ];
  int get bestStreak => _p.getInt(_kBest) ?? 0;
  int get streak => _p.getInt(_kStreak) ?? 0;

  /// Consecutive local days with at least one match (feeds the daily streak).
  int dayStreak(DateTime now) {
    final days = (_p.getStringList(_kDays) ?? []).toSet();
    var n = 0;
    var d = DateTime(now.year, now.month, now.day);
    if (!days.contains(_dayKey(d))) d = DateTime(d.year, d.month, d.day - 1);
    while (days.contains(_dayKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// True when today's golden match has not been used yet.
  bool goldenAvailable(DateTime now) =>
      PenaltyConfig.goldenEnabled && _p.getString(_kGolden) != _dayKey(now);

  Future<void> markGoldenUsed(DateTime now) =>
      _p.setString(_kGolden, _dayKey(now));

  Future<void> recordMatch(bool won, DateTime now) async {
    final r = [...recent, won];
    final cut = r.length > PenaltyConfig.recentGames
        ? r.sublist(r.length - PenaltyConfig.recentGames)
        : r;
    await _p.setString(_kRecent, cut.map((w) => w ? 'W' : 'L').join());
    final s = won ? streak + 1 : 0;
    await _p.setInt(_kStreak, s);
    if (s > bestStreak) await _p.setInt(_kBest, s);
    final days = <String>{
      ...(_p.getStringList(_kDays) ?? const <String>[]),
      _dayKey(now),
    }.toList()..sort();
    await _p.setStringList(
      _kDays,
      days.length > 60 ? days.sublist(days.length - 60) : days,
    );
  }
}
