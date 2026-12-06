import 'dart:math' as math;

/// Pure timing/geometry for the Subway-style intro (fox sprays a wall, the
/// wall wipes away, the fox runs). No engine types, so it is unit-testable.
abstract final class RunnerIntro {
  /// Clip name inside the fox GLB (v12+).
  static const clip = 'intro_spray';

  /// Spray window in clip playbackTime (seconds), from the designer.
  static const sprayStart = 1.0;
  static const sprayEnd = 2.15;

  /// Wall grid and placement (world units, run direction is +Z).
  static const cols = 16;
  static const rows = 8;
  static const tile = 0.3;
  static const wallZ = 3.6;
  static const tileDepth = 0.2;

  static double wallX(int c) => (c - (cols - 1) / 2) * tile;
  static double wallY(int r) => (r + 0.5) * tile;

  /// Diagonal sweep: each tile has a key in 0..1 (left to right, with a
  /// small row lag). A tile shrinks away when progress passes its key, so the
  /// last tile is the far corner, never a lone tile mid-wall.
  static const rowLag = 0.35;
  static const sweepEnd = 0.9; // progress at which the last tile starts to go
  static const shrink = 0.10; // progress span of the shrink

  static double key(int c, int r) =>
      (c + r * rowLag) / (cols - 1 + (rows - 1) * rowLag) * sweepEnd;

  /// Tile scale 1 -> 0 at progress [p].
  static double scale(int c, int r, double p) =>
      1 - ((p - key(c, r)) / shrink).clamp(0.0, 1.0);

  /// 0..1 spray progress at clip time [t].
  static double progress(double t) =>
      ((t - sprayStart) / (sprayEnd - sprayStart)).clamp(0.0, 1.0);

  static bool spraying(double t) => t >= sprayStart && t <= sprayEnd;

  /// Aim point (column, row as doubles) at time [t], null outside the spray
  /// window: the sweep front, with the row zigzagging up and down.
  static ({double c, double r})? target(double t) {
    if (!spraying(t)) return null;
    final p = progress(t);
    final maxKey = cols - 1 + (rows - 1) * rowLag;
    final r = (rows - 1) * (0.5 + 0.5 * math.sin(p * 14));
    final c = (p / sweepEnd * maxKey - r * rowLag).clamp(0.0, cols - 1.0);
    return (c: c, r: r);
  }

  /// Seconds before the clip end where the run clip is blended in.
  static const blend = 0.25;

  /// Fox yaw offset (radians, engine space) during the intro so the can side
  /// faces the chase camera; eased to 0 over the blend window.
  static const turn = 0.0;
}
