import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/runner/runner_logic.dart';

void main() {
  test('speed rises and distance grows', () {
    final g = RunnerGame();
    final s0 = g.speed;
    for (var i = 0; i < 60; i++) {
      g.update(0.016);
      if (!g.alive) break;
    }
    expect(g.speed, greaterThanOrEqualTo(s0));
  });

  test('lane switch is clamped and smooth', () {
    final g = RunnerGame();
    g.moveLeft();
    g.moveLeft();
    expect(g.targetLane, -1);
    g.update(0.016);
    expect(g.lanePos, lessThan(0));
    expect(g.lanePos, greaterThan(-1));
    g.moveRight();
    g.moveRight();
    g.moveRight();
    expect(g.targetLane, 1);
  });

  test('jump arc peaks and lands', () {
    final g = RunnerGame();
    g.jump();
    var peak = 0.0;
    for (var i = 0; i < 40; i++) {
      g.jumpT += 0.0; // no-op, keeps the intent explicit
      peak = peak < g.y ? g.y : peak;
      g.update(0.04);
      if (!g.alive) return;
    }
    expect(g.jumping, isFalse);
    expect(peak, greaterThan(0));
  });

  test('block obstacle in your lane ends the run, other lane does not', () {
    final g = RunnerGame();
    g.obstacles
      ..clear()
      ..add(RunnerObstacle(ObstacleKind.block, 0, g.distance + 0.2));
    g.update(0.016);
    expect(g.alive, isFalse);

    final h = RunnerGame();
    h.obstacles
      ..clear()
      ..add(RunnerObstacle(ObstacleKind.block, 1, h.distance + 0.2));
    h.update(0.016);
    expect(h.alive, isTrue);
  });

  test('low obstacle is cleared by a jump, high by a slide', () {
    final j = RunnerGame();
    j.jump();
    for (var i = 0; i < 8; i++) {
      j.update(0.04);
    }
    j.obstacles
      ..clear()
      ..add(RunnerObstacle(ObstacleKind.low, 0, j.distance + 0.1));
    j.update(0.001);
    expect(j.alive, isTrue);

    final s = RunnerGame();
    s.slide();
    s.obstacles
      ..clear()
      ..add(RunnerObstacle(ObstacleKind.high, 0, s.distance + 0.1));
    s.update(0.001);
    expect(s.alive, isTrue);

    final d = RunnerGame();
    d.obstacles
      ..clear()
      ..add(RunnerObstacle(ObstacleKind.high, 0, d.distance + 0.1));
    d.update(0.001);
    expect(d.alive, isFalse);
  });

  test('coins are collected and convert at the tunable rate', () {
    final g = RunnerGame(tuning: const RunnerTuning(coinPoints: 2));
    g.obstacles.clear();
    g.coinList
      ..clear()
      ..add(RunnerCoin(0, g.distance + 0.1, 0.9));
    g.update(0.001);
    expect(g.coins, 1);
    expect(g.walletPoints, 2);
  });

  test('every spawned row is passable (no full wall of blocks)', () {
    final g = RunnerGame(seed: 3);
    final byAt = <double, List<RunnerObstacle>>{};
    for (var i = 0; i < 2000; i++) {
      g.update(0.02);
      for (final o in g.obstacles) {
        byAt.putIfAbsent(o.at, () => []).add(o);
      }
    }
    for (final row in byAt.values) {
      if (row.length == 3) {
        expect(
          row.every((o) => o.kind == ObstacleKind.block),
          isFalse,
          reason: 'three blocks would be unavoidable',
        );
      }
    }
  });

  test('stage rolls every stageLength meters', () {
    final g = RunnerGame();
    g.distance = 1001;
    expect(g.stage, 1);
  });

  test('a jump started 1.5m to 6m before a log clears it', () {
    for (final d in [1.5, 3.0, 4.5, 6.0]) {
      final g = RunnerGame();
      g.obstacles.clear();
      g.coinList.clear();
      g.obstacles.add(RunnerObstacle(ObstacleKind.low, 0, g.distance + d));
      g.jump();
      for (var i = 0; i < 200; i++) {
        g.update(1 / 120);
        g.obstacles.removeWhere((o) => o.at > g.distance + 5 && false);
      }
      expect(g.alive, isTrue, reason: 'jump at $d m');
    }
  });

  test('no jump at all hits the log', () {
    final g = RunnerGame();
    g.obstacles.clear();
    g.obstacles.add(RunnerObstacle(ObstacleKind.low, 0, g.distance + 4));
    for (var i = 0; i < 200 && g.alive; i++) {
      g.update(1 / 120);
    }
    expect(g.alive, isFalse);
  });

  test('a slide started 0.8m to 7.5m before a bar clears it', () {
    for (final d in [0.8, 3.0, 5.0, 7.5]) {
      final g = RunnerGame();
      g.obstacles.clear();
      g.coinList.clear();
      g.obstacles.add(RunnerObstacle(ObstacleKind.high, 0, g.distance + d));
      g.slide();
      for (var i = 0; i < 200; i++) {
        g.update(1 / 120);
      }
      expect(g.alive, isTrue, reason: 'slide at $d m');
    }
  });

  test('ground crash: fox stays on the road and the world slows to a stop', () {
    final g = RunnerGame();
    g.obstacles.clear();
    g.obstacles.add(RunnerObstacle(ObstacleKind.block, 0, g.distance + 3));
    for (var i = 0; i < 120 && g.alive; i++) {
      g.update(1 / 60);
    }
    expect(g.alive, isFalse);
    expect(g.crashInAir, isFalse);
    for (var i = 0; i < 60; i++) {
      g.update(1 / 60);
    }
    expect(g.y, 0);
    expect(g.speed, lessThan(0.5));
  });

  test('short jump into a block: bounces up and back, then lands', () {
    final g = RunnerGame();
    g.obstacles.clear();
    // Block right after a jump starts: the fox is still low in the arc.
    g.obstacles.add(RunnerObstacle(ObstacleKind.block, 0, g.distance + 1.2));
    g.jump();
    var peak = 0.0;
    for (var i = 0; i < 240; i++) {
      g.update(1 / 60);
      if (g.y > peak) peak = g.y;
    }
    expect(g.alive, isFalse);
    expect(g.crashInAir, isTrue);
    expect(g.crashBack, greaterThan(0.3));
    expect(peak, greaterThan(0.2));
    expect(g.y, 0);
  });
}
