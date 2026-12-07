import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// "معركة السفن": turn-based naval duel on a 5x6 hex sea. Pure rules, AI,
/// economy and stats. Games pay GameCoins only. Everything marked PLACEHOLDER
/// is an economy value to tune with the user after the first try.

enum NavalDifficulty { easy, medium, hard }

abstract final class NavalConfig {
  static const cols = 5;
  static const rows = 6;
  static const hearts = 3;
  static const moveRange = 2;
  static const windMoveRange = 3; // straight along the wind
  static const fireRange = 3;
  static const rocks = 3;

  /// Stalemate guard: after this many rounds the match ends; more hearts
  /// wins, equal hearts is a draw (half the win coins, streak untouched).
  static const maxRounds = 20;

  /// The round counter turns red from this round (the draw is near).
  static const warnRound = 15;

  /// The first few matches show the tutorial hint and danger markers.
  static const tutorialMatches = 3;

  /// PLACEHOLDER: coins per win by difficulty, flawless (3 hearts left) bonus.
  static const winCoins = {
    NavalDifficulty.easy: 20,
    NavalDifficulty.medium: 40,
    NavalDifficulty.hard: 70,
  };
  static const flawlessBonusPct = 50;

  /// How often the medium/hard AI plays its best sailing move instead of a
  /// random one (PLACEHOLDER tuning, so no level is flawless).
  static const carefulness = {
    NavalDifficulty.easy: 0.0,
    NavalDifficulty.medium: 0.85,
    NavalDifficulty.hard: 0.97,
  };

  /// Easy AI fires this often when it has a shot.
  static const easyFireChance = 0.5;

  /// Win streaks that unlock a ship skin (cosmetic only).
  static const skinStreaks = [3, 5, 10];
}

/// Weekly "كنز القراصنة": the first win of the day on [weekday] drops a box.
abstract final class PirateWeek {
  static const enabled = false; // config flag, off by default
  static const weekday = DateTime.friday;
  static bool isActive(DateTime now) => enabled && now.weekday == weekday;
}

// ---------------- hex math (axial, pointy-top, odd-r offset board) ----------------

class Hex {
  const Hex(this.q, this.r);
  final int q;
  final int r;

  /// Board cell from offset (col, row), odd rows shifted right.
  factory Hex.fromOffset(int col, int row) =>
      Hex(col - (row - (row & 1)) ~/ 2, row);

  int get col => q + (r - (r & 1)) ~/ 2;
  int get row => r;

  Hex operator +(Hex o) => Hex(q + o.q, r + o.r);
  Hex scale(int k) => Hex(q * k, r * k);

  @override
  bool operator ==(Object other) =>
      other is Hex && other.q == q && other.r == r;
  @override
  int get hashCode => Object.hash(q, r);
  @override
  String toString() => 'Hex($q,$r)';

  int distanceTo(Hex o) {
    final dq = q - o.q, dr = r - o.r;
    return (dq.abs() + dr.abs() + (dq + dr).abs()) ~/ 2;
  }

  bool get onBoard =>
      row >= 0 && row < NavalConfig.rows && col >= 0 && col < NavalConfig.cols;
}

/// The 6 hex directions: E, NE, NW, W, SW, SE (index = wind index too).
const kHexDirs = [
  Hex(1, 0),
  Hex(1, -1),
  Hex(0, -1),
  Hex(-1, 0),
  Hex(-1, 1),
  Hex(0, 1),
];

List<Hex> allCells() => [
  for (var r = 0; r < NavalConfig.rows; r++)
    for (var c = 0; c < NavalConfig.cols; c++) Hex.fromOffset(c, r),
];

// ---------------- match ----------------

enum Side { player, enemy }

class NavalAction {
  const NavalAction.move(this.target) : fire = false;
  const NavalAction.fire(this.target) : fire = true;
  final bool fire;
  final Hex target;
}

class NavalOutcome {
  const NavalOutcome({
    required this.side,
    required this.action,
    this.hit = false,
    this.sank = false,
    this.windBoosted = false,
  });
  final Side side;
  final NavalAction action;
  final bool hit; // fire landed
  final bool sank;
  final bool windBoosted; // a 3-hex wind move
}

class NavalMatch {
  NavalMatch({
    required this.rocks,
    required this.playerPos,
    required this.enemyPos,
    required this.windDir,
  });

  /// New match: 3 rocks and start positions seeded from [rng] (the same seed
  /// always gives the same sea). Ships start at opposite ends, never on a rock.
  factory NavalMatch.create(Random rng) {
    final cells = allCells();
    final player = Hex.fromOffset(1 + rng.nextInt(3), NavalConfig.rows - 1);
    final enemy = Hex.fromOffset(1 + rng.nextInt(3), 0);
    // Rocks only in the middle rows, regenerated until no free cell is walled
    // in (a cell whose every neighbour is a rock or the edge is a dead end:
    // no move and possibly no legal shot).
    final middle = cells
        .where((h) => h.row >= 1 && h.row <= NavalConfig.rows - 2)
        .toList();
    var rocks = <Hex>{};
    for (var attempt = 0; attempt < 200; attempt++) {
      middle.shuffle(rng);
      rocks = middle.take(NavalConfig.rocks).toSet();
      if (!hasDeadEnd(rocks)) break;
    }
    return NavalMatch(
      rocks: rocks,
      playerPos: player,
      enemyPos: enemy,
      windDir: rng.nextInt(6),
    );
  }

  /// True when some non-rock cell has no non-rock neighbour on the board.
  static bool hasDeadEnd(Set<Hex> rocks) {
    for (final h in allCells()) {
      if (rocks.contains(h)) continue;
      final open = kHexDirs.any((d) {
        final n = h + d;
        return n.onBoard && !rocks.contains(n);
      });
      if (!open) return true;
    }
    return false;
  }

  final Set<Hex> rocks;
  Hex playerPos;
  Hex enemyPos;
  int windDir; // rotates one step per round
  int playerHearts = NavalConfig.hearts;
  int enemyHearts = NavalConfig.hearts;
  Side turn = Side.player;
  int round = 1;
  int shotsFiredByPlayer = 0;
  int hitsByPlayer = 0;
  int hitsOnPlayer = 0;

  bool get timedOut => round > NavalConfig.maxRounds;
  bool get isOver => playerHearts <= 0 || enemyHearts <= 0 || timedOut;
  bool get playerWon =>
      isOver && playerHearts > 0 && playerHearts > enemyHearts;
  bool get draw => timedOut && playerHearts == enemyHearts;
  bool get flawless =>
      playerWon && playerHearts == NavalConfig.hearts && enemyHearts <= 0;

  Hex posOf(Side s) => s == Side.player ? playerPos : enemyPos;
  Hex otherPos(Side s) => s == Side.player ? enemyPos : playerPos;

  bool isFree(Hex h) =>
      h.onBoard && !rocks.contains(h) && h != playerPos && h != enemyPos;

  /// Cells [side] can sail to this turn: up to 2 hexes (BFS around rocks and
  /// ships), or 3 in a straight line along the wind when all 3 are clear.
  Set<Hex> moves(Side side) {
    final from = posOf(side);
    final seen = <Hex>{from};
    var frontier = [from];
    for (var step = 0; step < NavalConfig.moveRange; step++) {
      final next = <Hex>[];
      for (final h in frontier) {
        for (final d in kHexDirs) {
          final n = h + d;
          if (!seen.contains(n) && isFree(n)) {
            seen.add(n);
            next.add(n);
          }
        }
      }
      frontier = next;
    }
    seen.remove(from);
    final out = {...seen};
    final w = kHexDirs[windDir % 6];
    var ok = true;
    for (var k = 1; k <= NavalConfig.windMoveRange; k++) {
      if (!isFree(from + w.scale(k))) {
        ok = false;
        break;
      }
    }
    if (ok) out.add(from + w.scale(NavalConfig.windMoveRange));
    return out;
  }

  bool isWindMove(Side side, Hex to) {
    final from = posOf(side);
    return from.distanceTo(to) == NavalConfig.windMoveRange &&
        to == from + kHexDirs[windDir % 6].scale(NavalConfig.windMoveRange);
  }

  /// Cells [side] may fire at: straight lines in the 6 directions, range 3,
  /// stopped by a rock (a rock blocks the cell and everything behind it) or by
  /// the first ship in the way (that cell is included).
  List<Hex> fireTargets(Side side) {
    final from = posOf(side);
    final out = <Hex>[];
    for (final d in kHexDirs) {
      for (var k = 1; k <= NavalConfig.fireRange; k++) {
        final h = from + d.scale(k);
        if (!h.onBoard || rocks.contains(h)) break;
        out.add(h);
        if (h == playerPos || h == enemyPos) break;
      }
    }
    return out;
  }

  /// Cells that [by] could shoot from where it is now (lines ignore ships, a
  /// rock blocks). Moving onto one of them means getting shot first.
  Set<Hex> dangerCells(Side by) {
    final from = posOf(by);
    final out = <Hex>{};
    for (final d in kHexDirs) {
      for (var k = 1; k <= NavalConfig.fireRange; k++) {
        final h = from + d.scale(k);
        if (!h.onBoard || rocks.contains(h)) break;
        out.add(h);
      }
    }
    return out;
  }

  bool canHit(Side side) => fireTargets(side).contains(otherPos(side));

  /// Apply one action for the side whose turn it is. Throws on an illegal one.
  NavalOutcome apply(NavalAction a) {
    if (isOver) throw StateError('match over');
    final side = turn;
    var hit = false;
    var sank = false;
    var wind = false;
    if (a.fire) {
      if (!fireTargets(side).contains(a.target)) {
        throw ArgumentError('illegal target ${a.target}');
      }
      if (side == Side.player) shotsFiredByPlayer++;
      if (a.target == otherPos(side)) {
        hit = true;
        if (side == Side.player) {
          enemyHearts--;
          hitsByPlayer++;
          sank = enemyHearts <= 0;
        } else {
          playerHearts--;
          hitsOnPlayer++;
          sank = playerHearts <= 0;
        }
      }
    } else {
      if (!moves(side).contains(a.target)) {
        throw ArgumentError('illegal move ${a.target}');
      }
      wind = isWindMove(side, a.target);
      if (side == Side.player) {
        playerPos = a.target;
      } else {
        enemyPos = a.target;
      }
    }
    final out = NavalOutcome(
      side: side,
      action: a,
      hit: hit,
      sank: sank,
      windBoosted: wind,
    );
    if (!isOver) {
      if (side == Side.player) {
        turn = Side.enemy;
      } else {
        turn = Side.player;
        round++;
        windDir = (windDir + 1) % 6; // the wind turns each round
      }
    }
    return out;
  }
}

// ---------------- AI ----------------

/// The pirate's turn. Easy: random sailing, fires half the time it has a
/// shot. Medium: always fires in range, otherwise lines up from max distance.
/// Hard: also uses the wind move, kites to range 3 and avoids the cells the
/// player can shoot after moving.
NavalAction aiAction(NavalMatch m, NavalDifficulty d, Random rng) {
  final me = Side.enemy;
  final shots = m.fireTargets(me);
  final canFire = shots.contains(m.playerPos);
  switch (d) {
    case NavalDifficulty.easy:
      if (canFire && rng.nextDouble() < NavalConfig.easyFireChance) {
        return NavalAction.fire(m.playerPos);
      }
      final mv = m.moves(me).toList();
      if (mv.isEmpty) {
        return canFire
            ? NavalAction.fire(m.playerPos)
            : NavalAction.fire(shots.first);
      }
      return NavalAction.move(mv[rng.nextInt(mv.length)]);
    case NavalDifficulty.medium:
    case NavalDifficulty.hard:
      if (canFire) return NavalAction.fire(m.playerPos);
      final hard = d == NavalDifficulty.hard;
      var cells = m.moves(me);
      if (!hard) {
        cells = cells.where((h) => !m.isWindMove(me, h)).toSet();
      }
      if (cells.isEmpty) {
        return shots.isNotEmpty
            ? NavalAction.fire(shots.first)
            : NavalAction.fire(
                m.enemyPos + kHexDirs[0],
              ); // unreachable in practice
      }
      if (rng.nextDouble() >= NavalConfig.carefulness[d]!) {
        final l = cells.toList();
        return NavalAction.move(l[rng.nextInt(l.length)]);
      }
      Hex? best;
      var bestScore = -1e9;
      for (final c in cells) {
        final s = _score(m, c, hard) + rng.nextDouble() * 0.01;
        if (s > bestScore) {
          bestScore = s;
          best = c;
        }
      }
      return NavalAction.move(best!);
  }
}

double _score(NavalMatch m, Hex cell, bool hard) {
  final dist = cell.distanceTo(m.playerPos);
  // Lines are symmetric: whoever SAILS INTO a line gets shot first. Both
  // levels avoid stepping into the player's line when a safe cell exists.
  if (_hasLine(m, cell, m.playerPos)) return -50.0 - dist;
  final spots = m.moves(Side.player);
  var trap = 0;
  for (final p in spots) {
    if (_hasLine(m, p, cell)) trap++;
  }
  if (!hard) {
    // medium: hover at max firing distance, mild trap sense
    return trap * 0.5 - (dist - NavalConfig.fireRange).abs();
  }
  // hard: sit where most of the player's moves would line up with it (trap),
  // stay close to keep the pressure, and use the wind move to get there.
  return trap * 2.0 - dist * 0.4;
}

/// True when [from] could shoot [to] along a clear straight line.
bool _hasLine(NavalMatch m, Hex from, Hex to) {
  for (final d in kHexDirs) {
    for (var k = 1; k <= NavalConfig.fireRange; k++) {
      final h = from + d.scale(k);
      if (!h.onBoard || m.rocks.contains(h)) break;
      if (h == to) return true;
    }
  }
  return false;
}

// ---------------- economy ----------------

int navalCoins(NavalDifficulty d, NavalMatch m) {
  final base = NavalConfig.winCoins[d]!;
  if (m.draw) return base ~/ 2; // a draw pays half a win
  if (!m.playerWon) return 0;
  return m.flawless ? base + base * NavalConfig.flawlessBonusPct ~/ 100 : base;
}

// ---------------- skins ----------------

/// Cosmetic ship skins unlocked by win streaks. Stored with the wardrobe
/// (ShopStore.shipSkins) so they sync with the rest of his data.
class ShipSkin {
  const ShipSkin(this.id, this.name, this.streak, this.sail, this.trim);
  final String id;
  final String name;
  final int streak; // win streak that unlocks it (0 = always)
  final int sail; // ARGB
  final int trim;
}

const kShipSkins = <ShipSkin>[
  ShipSkin('ship_default', 'السفينة العادية', 0, 0xFFF5F0E1, 0xFF7A5230),
  ShipSkin('ship_emerald', 'سفينة الزمرد', 3, 0xFF2EAD6B, 0xFFE8D18A),
  ShipSkin('ship_gold', 'سفينة الذهب', 5, 0xFFF2C14E, 0xFF2E7D32),
  ShipSkin('ship_ember', 'سفينة الجمر', 10, 0xFFD9483B, 0xFFF2C14E),
];

ShipSkin? skinForStreak(int streak) {
  ShipSkin? best;
  for (final s in kShipSkins) {
    if (s.streak > 0 && streak >= s.streak) best = s;
  }
  return best;
}

// ---------------- stats ----------------

/// Local persistent stats: win streak (wins in a row; a loss resets it, an
/// abandoned match records nothing), best streak, per-day pirate-week drop.
class NavalStats {
  NavalStats._(this._p);
  static const _kStreak = 'naval_streak_v1';
  static const _kBest = 'naval_best_streak_v1';
  static const _kWins = 'naval_wins_v1';
  static const _kMatches = 'naval_matches_v1';
  static const _kPirateDay = 'naval_pirate_day_v1';
  final SharedPreferences _p;

  static Future<NavalStats> load() async =>
      NavalStats._(await SharedPreferences.getInstance());

  int get streak => _p.getInt(_kStreak) ?? 0;
  int get bestStreak => _p.getInt(_kBest) ?? 0;
  int get wins => _p.getInt(_kWins) ?? 0;

  /// Matches finished, or abandoned after the first action.
  int get matches => _p.getInt(_kMatches) ?? 0;

  /// Record a finished match. Returns the skin newly unlocked by this win
  /// (exactly at a streak threshold), if any.
  Future<ShipSkin?> record(bool won) async {
    await _p.setInt(_kMatches, matches + 1);
    if (!won) {
      await _p.setInt(_kStreak, 0);
      return null;
    }
    final s = streak + 1;
    await _p.setInt(_kStreak, s);
    await _p.setInt(_kWins, wins + 1);
    if (s > bestStreak) await _p.setInt(_kBest, s);
    for (final k in kShipSkins) {
      if (k.streak == s) return k;
    }
    return null;
  }

  /// A draw counts as a played match but leaves the streak alone.
  Future<void> recordDraw() => _p.setInt(_kMatches, matches + 1);

  /// Skins the best streak already earned (idempotent; run on load so a kill
  /// between recording a win and unlocking never loses a skin).
  List<ShipSkin> earnedSkins() => [
    for (final k in kShipSkins)
      if (k.streak > 0 && k.streak <= bestStreak) k,
  ];

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool pirateDropAvailable(DateTime now) =>
      PirateWeek.isActive(now) && _p.getString(_kPirateDay) != _dayKey(now);

  Future<void> markPirateDrop(DateTime now) =>
      _p.setString(_kPirateDay, _dayKey(now));
}
