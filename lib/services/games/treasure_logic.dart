import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// All economy numbers for "جزيرة الكنز" in one place. PLACEHOLDERS: the
/// values are to be tuned with the user after the first try.
class TreasureConfig {
  const TreasureConfig._();
  static const int side = 6;
  static const int tiles = side * side;
  static const int digsPerDay = 3;
  static const int pouchMin = 5;
  static const int pouchMax = 15;
  static const int gemMin = 20;
  static const int gemMax = 30;
  static const int crabSteal = 5;

  /// Tile counts on the 36-tile map (the rest is sand). Exactly one chest.
  static const int pouches = 9;
  static const int gems = 3;
  static const int crabs = 4;
  static const int chests = 1;
}

enum TreasureTile { sand, pouch, gem, crab, chest }

/// Today's map. The same day always gives the same map (seeded by the date),
/// so the grid survives an app restart even before anything is persisted.
List<TreasureTile> generateTreasureMap(DateTime day, {int salt = 0}) {
  final seed = day.year * 10000 + day.month * 100 + day.day + salt * 7919;
  final rng = Random(seed);
  final tiles = <TreasureTile>[
    for (var i = 0; i < TreasureConfig.chests; i++) TreasureTile.chest,
    for (var i = 0; i < TreasureConfig.gems; i++) TreasureTile.gem,
    for (var i = 0; i < TreasureConfig.pouches; i++) TreasureTile.pouch,
    for (var i = 0; i < TreasureConfig.crabs; i++) TreasureTile.crab,
  ];
  while (tiles.length < TreasureConfig.tiles) {
    tiles.add(TreasureTile.sand);
  }
  tiles.shuffle(rng);
  return tiles;
}

/// What one dig gave.
class DigResult {
  DigResult(
    this.index,
    this.tile, {
    this.coins = 0,
    this.stolen = 0,
    this.granted = false,
  });

  /// True once the reward was paid. A dig saved with granted=false (app
  /// killed between the save and the payout) is paid again on the next load.
  bool granted;
  final int index;
  final TreasureTile tile;

  /// Coins paid out (pouch / gem). The chest pays through the box flow.
  final int coins;

  /// Coins the crab took (never more than today's haul so far).
  final int stolen;

  /// Change to today's haul.
  int get net => coins - stolen;
}

/// Per-day state, persisted in SharedPreferences. The reset is a date change:
/// at midnight the map, digs and haul start fresh.
class TreasureState {
  TreasureState._(this._p, this.day, this.map, this.salt);
  static const _kInstall = 'treasure_install_id_v1';
  static const _kDay = 'treasure_day_v1';
  static const _kDug = 'treasure_dug_v1'; // "index:coins:stolen"
  static const _kBest = 'treasure_best_haul_v1';

  final SharedPreferences _p;
  DateTime day;
  final int salt;
  List<TreasureTile> map;
  final List<DigResult> dug = [];

  static String keyOf(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Random per-install id (not the user's name): every install gets its own
  /// daily map, so positions can't be shared between people.
  static Future<int> installSalt() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getInt(_kInstall);
    if (id == null) {
      id = Random().nextInt(1 << 30) + 1;
      await p.setInt(_kInstall, id);
    }
    return id;
  }

  static Future<TreasureState> load(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    final salt = await installSalt();
    final s = TreasureState._(
      p,
      now,
      generateTreasureMap(now, salt: salt),
      salt,
    );
    if (p.getString(_kDay) == keyOf(now)) {
      for (final e in p.getStringList(_kDug) ?? const <String>[]) {
        final parts = e.split(':');
        if (parts.length < 3) continue;
        final i = int.tryParse(parts[0]);
        if (i == null || i < 0 || i >= TreasureConfig.tiles) continue;
        s.dug.add(
          DigResult(
            i,
            s.map[i],
            coins: int.tryParse(parts[1]) ?? 0,
            stolen: int.tryParse(parts[2]) ?? 0,
            // old 3-field saves were already paid
            granted: parts.length < 4 || parts[3] == '1',
          ),
        );
      }
    }
    return s;
  }

  /// True when the stored day is no longer today (midnight passed).
  bool isStale(DateTime now) => keyOf(now) != keyOf(day);

  int get digsLeft => max(0, TreasureConfig.digsPerDay - dug.length);
  bool get exhausted => digsLeft == 0;
  int get haul => max(0, dug.fold<int>(0, (a, d) => a + d.net));
  int get chestsFound => dug.where((d) => d.tile == TreasureTile.chest).length;
  int get bestHaul => _p.getInt(_kBest) ?? 0;
  bool isDug(int i) => dug.any((d) => d.index == i);
  DigResult? resultAt(int i) {
    for (final d in dug) {
      if (d.index == i) return d;
    }
    return null;
  }

  /// Dig tile [i]. Null when there is no dig left or the tile is already open.
  /// Persists the dig BEFORE returning so the caller can award first and
  /// animate second without the result being lost.
  Future<DigResult?> dig(int i, {Random? random}) async {
    if (i < 0 || i >= TreasureConfig.tiles) return null;
    if (exhausted || isDug(i)) return null;
    final r = random ?? Random();
    final tile = map[i];
    var coins = 0;
    var stolen = 0;
    switch (tile) {
      case TreasureTile.pouch:
        coins =
            TreasureConfig.pouchMin +
            r.nextInt(TreasureConfig.pouchMax - TreasureConfig.pouchMin + 1);
      case TreasureTile.gem:
        coins =
            TreasureConfig.gemMin +
            r.nextInt(TreasureConfig.gemMax - TreasureConfig.gemMin + 1);
      case TreasureTile.crab:
        stolen = min(TreasureConfig.crabSteal, haul);
      case TreasureTile.sand:
      case TreasureTile.chest:
        break;
    }
    final res = DigResult(i, tile, coins: coins, stolen: stolen);
    dug.add(res);
    await _p.setString(_kDay, keyOf(day));
    await _save();
    return res;
  }

  Future<void> _save() async {
    await _p.setStringList(_kDug, [
      for (final d in dug)
        '${d.index}:${d.coins}:${d.stolen}:${d.granted ? 1 : 0}',
    ]);
    if (haul > bestHaul) await _p.setInt(_kBest, haul);
  }

  /// Digs whose reward was never paid (crash between save and payout).
  List<DigResult> get ungranted => [
    for (final d in dug)
      if (!d.granted) d,
  ];

  /// Call right after the reward was paid.
  Future<void> markGranted(DigResult d) async {
    d.granted = true;
    await _save();
  }
}
