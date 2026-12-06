import 'dart:math' as math;

/// Tunable numbers for the 3D runner. Nothing here touches the GPU, so the
/// whole game rule set is unit-testable.
class RunnerTuning {
  const RunnerTuning({
    this.laneWidth = 2.1,
    this.baseSpeed = 9.5,
    this.maxSpeed = 22.0,
    this.accel = 0.12,
    this.jumpDuration = 0.8,
    this.jumpHeight = 2.2,
    this.slideDuration = 0.9,
    this.laneSwitchSeconds = 0.16,
    this.horizon = 90.0,
    this.coinPoints = 1.0,
    this.stageLength = 1000.0,
    this.twoStarMeters = 800,
    this.threeStarMeters = 2000,
    this.hitBack = 0.5,
    this.hitFront = 0.7,
    this.lowClearHeight = 0.6,
    this.lowHitBack = 0.3,
    this.lowHitFront = 0.4,
    this.highHitBack = 0.3,
    this.highHitFront = 0.4,
  });

  /// Distance between lane centers (world units). Designer: 2.1.
  final double laneWidth;
  final double baseSpeed;
  final double maxSpeed;

  /// Speed gained per second.
  final double accel;
  final double jumpDuration;
  final double jumpHeight;
  final double slideDuration;
  final double laneSwitchSeconds;

  /// How far ahead things are spawned.
  final double horizon;

  /// Wallet points per coin. PLACEHOLDER rate, not confirmed by the user.
  final double coinPoints;
  final double stageLength;
  final int twoStarMeters;
  final int threeStarMeters;
  final double hitBack;
  final double hitFront;

  /// Fox height that clears a low log (the log is 0.9 tall; this leaves a
  /// small forgiveness so a slightly early or late jump still counts).
  final double lowClearHeight;

  /// Narrower hit window for jumpable logs (round, so the corners are soft).
  final double lowHitBack;
  final double lowHitFront;

  /// Narrower hit window for slide-under bars (forgiving, like the logs).
  final double highHitBack;
  final double highHitFront;
}

enum ObstacleKind {
  /// Jump over it.
  low,

  /// Slide under it.
  high,

  /// Change lane.
  block,
}

class RunnerObstacle {
  RunnerObstacle(this.kind, this.lane, this.at);
  final ObstacleKind kind;

  /// -1 left, 0 middle, 1 right (screen side).
  final int lane;

  /// Absolute distance along the track.
  final double at;
}

class RunnerCoin {
  RunnerCoin(this.lane, this.at, this.height);
  final int lane;
  final double at;
  final double height;
  bool taken = false;
}

class RunnerGame {
  RunnerGame({this.tuning = const RunnerTuning(), int seed = 7})
    : _rng = math.Random(seed) {
    speed = tuning.baseSpeed;
    _spawnUntil = 24;
    _fill();
  }

  final RunnerTuning tuning;
  final math.Random _rng;

  bool alive = true;
  double distance = 0;
  double speed = 0;
  int coins = 0;
  int targetLane = 0;

  /// Smoothed lane position in lane units (-1..1).
  double lanePos = 0;
  double jumpT = -1;
  double slideT = -1;
  double elapsed = 0;

  final List<RunnerObstacle> obstacles = [];
  final List<RunnerCoin> coinList = [];
  double _spawnUntil = 0;

  bool get jumping => jumpT >= 0;
  bool get sliding => slideT >= 0;

  /// Seconds since the crash (0 while alive) and what kind it was.
  double crashT = 0;
  bool crashInAir = false;

  /// Metres the fox is knocked back toward the camera after a crash.
  double crashBack = 0;
  double _crashStartY = 0;

  /// Height of the fox above the road.
  double get y {
    if (!alive) {
      // Air crash: a small hop away from the obstacle, then gravity.
      if (!crashInAir) return 0;
      final h = _crashStartY + 2.6 * crashT - 0.5 * 14.0 * crashT * crashT;
      return h < 0 ? 0 : h;
    }
    if (!jumping) return 0;
    final p = (jumpT / tuning.jumpDuration).clamp(0.0, 1.0);
    return math.sin(p * math.pi) * tuning.jumpHeight;
  }

  int get stage => (distance ~/ tuning.stageLength);

  int get meters => distance.floor();

  int get score => meters + coins * 10;

  int get stars {
    if (meters >= tuning.threeStarMeters) return 3;
    if (meters >= tuning.twoStarMeters) return 2;
    if (meters >= 300) return 1;
    return 0;
  }

  int get walletPoints => (coins * tuning.coinPoints).round();

  void moveLeft() {
    if (alive && targetLane > -1) targetLane--;
  }

  void moveRight() {
    if (alive && targetLane < 1) targetLane++;
  }

  void jump() {
    if (!alive || jumping) return;
    slideT = -1;
    jumpT = 0;
  }

  void slide() {
    if (!alive) return;
    if (jumping) {
      // Fast fall: cut the jump short.
      jumpT = -1;
    }
    slideT = 0;
  }

  void update(double dt) {
    if (!alive) {
      // Crash animation only: the world stops, the fox tumbles.
      dt = dt.clamp(0.0, 0.05);
      crashT += dt;
      speed = speed * math.exp(-9 * dt);
      distance += speed * dt;
      if (crashInAir) {
        crashBack = math.min(1.4, crashBack + 5.0 * dt * math.exp(-2 * crashT));
      }
      return;
    }
    dt = dt.clamp(0.0, 0.05);
    elapsed += dt;
    speed = math.min(tuning.maxSpeed, speed + tuning.accel * dt);
    distance += speed * dt;

    final step = dt / tuning.laneSwitchSeconds;
    if (lanePos < targetLane) {
      lanePos = math.min(targetLane.toDouble(), lanePos + step);
    } else if (lanePos > targetLane) {
      lanePos = math.max(targetLane.toDouble(), lanePos - step);
    }
    if (jumping) {
      jumpT += dt;
      if (jumpT >= tuning.jumpDuration) jumpT = -1;
    }
    if (sliding) {
      slideT += dt;
      if (slideT >= tuning.slideDuration) slideT = -1;
    }

    _fill();
    _collide();
    obstacles.removeWhere((o) => o.at < distance - 8);
    coinList.removeWhere((c) => c.taken || c.at < distance - 8);
  }

  bool _inLane(int lane) => (lanePos - lane).abs() < 0.55;

  void _collide() {
    for (final o in obstacles) {
      final rel = o.at - distance;
      final (back, front) = switch (o.kind) {
        ObstacleKind.low => (tuning.lowHitBack, tuning.lowHitFront),
        ObstacleKind.high => (tuning.highHitBack, tuning.highHitFront),
        ObstacleKind.block => (tuning.hitBack, tuning.hitFront),
      };
      if (rel < -back || rel > front) continue;
      if (!_inLane(o.lane)) continue;
      final cleared = switch (o.kind) {
        ObstacleKind.low => y > tuning.lowClearHeight,
        ObstacleKind.high => sliding,
        ObstacleKind.block => false,
      };
      if (!cleared) {
        // A jump that is still short (low in the arc) crashes in the air:
        // the fox bounces off and falls instead of just stopping.
        crashInAir = y > 0.15;
        _crashStartY = y;
        alive = false;
        return;
      }
    }
    for (final c in coinList) {
      if (c.taken) continue;
      final rel = c.at - distance;
      if (rel < -0.8 || rel > 0.8) continue;
      if (!_inLane(c.lane)) continue;
      if ((c.height - (y + 0.8)).abs() > 1.3) continue;
      c.taken = true;
      coins++;
    }
  }

  void _fill() {
    while (_spawnUntil < distance + tuning.horizon) {
      _spawnRow(_spawnUntil);
      // Rows get a bit denser with speed but never unfair.
      _spawnUntil += 14 + _rng.nextDouble() * 8 + speed * 0.35;
    }
  }

  void _spawnRow(double at) {
    final r = _rng.nextInt(6);
    final blockedLanes = <int>{};
    void add(ObstacleKind k, int lane) {
      obstacles.add(RunnerObstacle(k, lane, at));
      blockedLanes.add(lane);
    }

    switch (r) {
      case 0:
        add(ObstacleKind.low, _rng.nextInt(3) - 1);
      case 1:
        add(ObstacleKind.high, _rng.nextInt(3) - 1);
      case 2:
        add(ObstacleKind.block, _rng.nextInt(3) - 1);
      case 3:
        // Two lanes blocked with a jumpable log in the third: always passable.
        final free = _rng.nextInt(3) - 1;
        for (final l in const [-1, 0, 1]) {
          if (l != free) add(ObstacleKind.block, l);
        }
      case 4:
        // Full-width beam: slide under.
        for (final l in const [-1, 0, 1]) {
          add(ObstacleKind.high, l);
        }
      default:
        // Full-width low logs: jump.
        for (final l in const [-1, 0, 1]) {
          add(ObstacleKind.low, l);
        }
    }
    // Coin arc in a free lane, or an arc over a low obstacle.
    final free = [
      for (final l in const [-1, 0, 1])
        if (!blockedLanes.contains(l)) l,
    ];
    if (free.isNotEmpty && _rng.nextBool()) {
      final lane = free[_rng.nextInt(free.length)];
      for (var i = 0; i < 7; i++) {
        coinList.add(RunnerCoin(lane, at - 9 + i * 1.6, 1.0));
      }
    } else if (blockedLanes.length == 1 && r == 0) {
      final lane = blockedLanes.first;
      for (var i = 0; i < 7; i++) {
        final h = 1.0 + math.sin(i / 6 * math.pi) * 1.6;
        coinList.add(RunnerCoin(lane, at - 5 + i * 1.6, h));
      }
    }
  }
}
