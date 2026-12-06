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

  /// Serpentine order, left to right, rows alternate direction.
  static List<int> order() {
    final out = <int>[];
    for (var c = 0; c < cols; c++) {
      for (var k = 0; k < rows; k++) {
        final r = c.isEven ? k : rows - 1 - k;
        out.add(c * rows + r);
      }
    }
    return out;
  }

  /// 0..1 spray progress at clip time [t].
  static double progress(double t) =>
      ((t - sprayStart) / (sprayEnd - sprayStart)).clamp(0.0, 1.0);

  static bool spraying(double t) => t >= sprayStart && t <= sprayEnd;

  /// How many tiles (from the start of [order]) are wiped at time [t].
  static int wiped(double t) =>
      (progress(t) * cols * rows).floor().clamp(0, cols * rows);

  /// Tile index (c * rows + r) the nozzle is aiming at, or null outside the
  /// spray window.
  static int? target(double t) {
    if (!spraying(t)) return null;
    final o = order();
    return o[math.min(wiped(t), o.length - 1)];
  }
}
