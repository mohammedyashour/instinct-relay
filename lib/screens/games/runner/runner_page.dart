import 'dart:math' as math;

import 'package:flutter/material.dart' hide Material;
import 'package:flutter_scene/scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../../services/game_coins.dart';
import '../../../services/runner_music.dart';
import '../widgets/game_result_dialog.dart';
import '../../../services/fox_outfit_nodes.dart';
import 'runner_intro.dart';
import 'runner_logic.dart';

/// Stage look: colors from the designer's stage.html. Crossfaded by lerping.
class _Stage {
  const _Stage({
    required this.name,
    required this.skyTop,
    required this.skyMid,
    required this.skyLow,
    required this.fog,
    required this.ground,
    required this.track,
    required this.edge,
    required this.leaf,
    required this.trunk,
    required this.obstacle,
  });
  final String name;
  final Color skyTop, skyMid, skyLow, fog, ground, track, edge;
  final Color leaf, trunk, obstacle;
}

const _stages = <_Stage>[
  _Stage(
    name: 'الغابة',
    skyTop: Color(0xFF3FB6F2),
    skyMid: Color(0xFFBDE8FA),
    skyLow: Color(0xFFF3F7C9),
    fog: Color(0xFFCFEFD0),
    ground: Color(0xFF4FA84A),
    track: Color(0xFFB59A78),
    edge: Color(0xFF8B6B43),
    leaf: Color(0xFF2E8B3A),
    trunk: Color(0xFF7A5230),
    obstacle: Color(0xFF8B5E3C),
  ),
  _Stage(
    name: 'الثلج',
    skyTop: Color(0xFF6E9ED8),
    skyMid: Color(0xFFBFD8F2),
    skyLow: Color(0xFFF6FAFF),
    fog: Color(0xFFDCE9F6),
    ground: Color(0xFFEEF5FC),
    track: Color(0xFFA9BCD4),
    edge: Color(0xFFFFFFFF),
    leaf: Color(0xFFDDEBF7),
    trunk: Color(0xFF6B4B34),
    obstacle: Color(0xFFA5D8FF),
  ),
  _Stage(
    name: 'المطر',
    skyTop: Color(0xFF1E2B45),
    skyMid: Color(0xFF3A4C6E),
    skyLow: Color(0xFF6A7F9E),
    fog: Color(0xFF4A5D78),
    ground: Color(0xFF2B4A3E),
    track: Color(0xFF454C5C),
    edge: Color(0xFFFFD166),
    leaf: Color(0xFF2F5D4A),
    trunk: Color(0xFF3F3A33),
    obstacle: Color(0xFFCDD1D8),
  ),
  _Stage(
    name: 'الصحراء',
    skyTop: Color(0xFFFF7A3C),
    skyMid: Color(0xFFFFB86B),
    skyLow: Color(0xFFFFE9B8),
    fog: Color(0xFFF6C58E),
    ground: Color(0xFFE6B772),
    track: Color(0xFFC29A6B),
    edge: Color(0xFFFFF1D0),
    leaf: Color(0xFF3E9B3B),
    trunk: Color(0xFF3E9B3B),
    obstacle: Color(0xFFB07A4C),
  ),
];

/// Scene numbers from the designer (stage.html): chase camera, FOV 62.
class _Cam {
  static const double height = 5.2;
  static const double back = -6.2;
  static const double lookY = 0.6;
  static const double lookZ = 9.0;
  static const double fovDeg = 62;
  static const double follow = 0.97;
}

const _foxAsset = 'assets/models/phoenix_fox_hunyuan_rigged_v1.glb';
const _coinAsset = 'assets/models/item_coin_fox_blockout.glb';
const _canAsset = 'assets/models/item_spray_can.glb';
const _hintsKey = 'runner_hints_seen_v1';

/// Tunables for the look and feel, kept together so they are easy to change.
class RunnerLook {
  static const double coinScale = 1.0;
  static const int treesPerSide = 14;
  static const double treeSpacing = 6.5;
  static const int coinPool = 48;
  static const int obstaclePool = 24;
  static const double swipePixels = 36;
}

class RunnerPage extends StatefulWidget {
  const RunnerPage({super.key});

  @override
  State<RunnerPage> createState() => _RunnerPageState();
}

class _Drop {
  vm.Vector3 pos = vm.Vector3.zero();
  vm.Vector3 vel = vm.Vector3.zero();
  double life = 0;
  double max = 1;
}

class _Pool {
  _Pool(this.nodes);
  final List<Node> nodes;
  int used = 0;
  Node? take() => used < nodes.length ? nodes[used++] : null;
  void reset() {
    for (final n in nodes) {
      n.visible = false;
    }
    used = 0;
  }
}

class _RunnerPageState extends State<RunnerPage> with WidgetsBindingObserver {
  final RunnerMusic _music = RunnerMusic();
  Scene? _scene;
  PerspectiveCamera? _camera;
  String? _error;
  String _status = 'يجهّز المشهد 3D…';

  Node? _fox;
  final Map<String, AnimationClip> _clips = {};
  String? _clipName;

  late RunnerGame _game;

  // Intro: 0 = not started, 1 = playing, 2 = finished or skipped.
  int _intro = 0;
  bool _introAvailable = false;
  double _introEnd = 3.0;
  Node? _can;
  vm.Matrix4 _canBase = vm.Matrix4.identity();
  Node? _nozzle;
  final List<Node> _wall = [];
  final List<Node> _sprayNodes = [];
  final List<_Drop> _drops = [];
  double _sprayCarry = 0;
  bool _paused = false;
  bool _over = false;
  bool _showHints = false;
  bool _resultShown = false;

  /// Device checks, flippable from the pause menu in case the first run on
  /// the phone shows them reversed.
  bool _flipSwipe = false;

  late PhysicallyBasedMaterial _groundM, _trackM, _edgeM, _leafM, _trunkM;
  late PhysicallyBasedMaterial _obstacleM, _beamM, _dashM;
  final Map<ObstacleKind, _Pool> _obstacles = {};
  _Pool? _coins;
  final List<Node> _trees = [];
  final List<Node> _dashes = [];

  Color _skyTop = _stages[0].skyTop;
  Color _skyMid = _stages[0].skyMid;
  Color _skyLow = _stages[0].skyLow;
  int _appliedStage = -1;
  double _stageBlend = 1;
  _Stage _from = _stages[0];
  _Stage _to = _stages[0];

  double _dragX = 0, _dragY = 0;
  bool _swiped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = RunnerGame(seed: DateTime.now().millisecondsSinceEpoch & 0xffff);
    _init();
    SharedPreferences.getInstance().then((p) {
      if (mounted && !(p.getBool(_hintsKey) ?? false)) {
        setState(() => _showHints = true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_over && _scene != null) _music.start(stage: _game.stage);
    } else {
      _music.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _music.dispose();
    super.dispose();
  }

  PhysicallyBasedMaterial _mat(Color c, {double rough = 0.9}) {
    final m = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(c.r, c.g, c.b, 1)
      ..metallicFactor = 0
      ..roughnessFactor = rough;
    return m;
  }

  void _tint(PhysicallyBasedMaterial m, Color c) {
    m.baseColorFactor = vm.Vector4(c.r, c.g, c.b, 1);
  }

  Node _boxNode(
    double x,
    double y,
    double z,
    double cx,
    double cy,
    double cz,
    Material m,
  ) {
    return Node(
      localTransform: vm.Matrix4.translation(vm.Vector3(cx, cy, cz)),
      mesh: Mesh(CuboidGeometry(vm.Vector3(x, y, z)), m),
    );
  }

  Future<void> _init() async {
    try {
      await Scene.initializeStaticResources();
      final scene = Scene();
      final s0 = _stages[0];
      _groundM = _mat(s0.ground);
      _trackM = _mat(s0.track);
      _edgeM = _mat(s0.edge);
      _leafM = _mat(s0.leaf);
      _trunkM = _mat(s0.trunk);
      _obstacleM = _mat(s0.obstacle);
      _beamM = _mat(const Color(0xFFFF9F1C));
      _dashM = _mat(const Color(0xFFFFFFFF));

      scene.fog
        ..enabled = true
        ..mode = FogMode.linear
        ..start = 30
        ..end = 140
        ..color = _linear(s0.fog);

      // Ground and road (static; the world scrolls through entities).
      scene.add(
        Node(
          localTransform: vm.Matrix4.translation(vm.Vector3(0, -0.02, 100)),
          mesh: Mesh(PlaneGeometry(width: 400, depth: 400), _groundM),
        ),
      );
      scene.add(
        Node(
          localTransform: vm.Matrix4.translation(vm.Vector3(0, 0, 100)),
          mesh: Mesh(PlaneGeometry(width: 7.2, depth: 400), _trackM),
        ),
      );
      for (final s in const [-1.0, 1.0]) {
        scene.add(_boxNode(0.35, 0.12, 400, s * 3.75, 0.05, 100, _edgeM));
      }
      for (var i = 0; i < 40; i++) {
        for (final l in const [-1.0, 1.0]) {
          final d = _boxNode(0.12, 0.02, 1.8, l * 1.05, 0.02, 0, _dashM);
          d.visible = true;
          scene.add(d);
          _dashes.add(d);
        }
      }

      // Trees (recycled).
      for (var side = 0; side < 2; side++) {
        for (var i = 0; i < RunnerLook.treesPerSide; i++) {
          final t = Node();
          t.add(
            Node(
              localTransform: vm.Matrix4.translation(vm.Vector3(0, 1.0, 0)),
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 0.28,
                  topRadius: 0.2,
                  height: 2.0,
                  radialSegments: 8,
                ),
                _trunkM,
              ),
            ),
          );
          t.add(
            Node(
              localTransform: vm.Matrix4.translation(vm.Vector3(0, 3.6, 0)),
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 1.5,
                  topRadius: 0,
                  height: 3.6,
                  radialSegments: 8,
                ),
                _leafM,
              ),
            ),
          );
          scene.add(t);
          _trees.add(t);
        }
      }

      // Obstacles.
      Node log() => Node(
        localTransform: vm.Matrix4.translation(vm.Vector3(0, 0.45, 0)),
        mesh: Mesh(
          CylinderGeometry(
            bottomRadius: 0.45,
            topRadius: 0.45,
            height: 1.8,
            radialSegments: 12,
          ),
          _obstacleM,
        ),
      )..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2);
      Node beam() {
        final n = Node();
        n.add(_boxNode(1.9, 0.6, 0.35, 0, 0.85, 0, _beamM));
        for (final s in const [-0.85, 0.85]) {
          n.add(_boxNode(0.25, 1.15, 0.25, s, 0.57, 0, _obstacleM));
        }
        return n;
      }

      Node block() => _boxNode(1.7, 1.6, 1.3, 0, 0.8, 0, _obstacleM);
      for (final e in <ObstacleKind, Node Function()>{
        ObstacleKind.low: log,
        ObstacleKind.high: beam,
        ObstacleKind.block: block,
      }.entries) {
        final nodes = <Node>[];
        for (var i = 0; i < RunnerLook.obstaclePool; i++) {
          final n = e.value();
          n.visible = false;
          scene.add(n);
          nodes.add(n);
        }
        _obstacles[e.key] = _Pool(nodes);
      }

      // Coins: the fox coin GLB, cloned.
      final coin = await Node.fromGlbAsset(_coinAsset);
      final coinNodes = <Node>[];
      for (var i = 0; i < RunnerLook.coinPool; i++) {
        final c = coin.clone();
        c.visible = false;
        scene.add(c);
        coinNodes.add(c);
      }
      _coins = _Pool(coinNodes);

      // Fox.
      final fox = await Node.fromGlbAsset(_foxAsset);
      applyFoxOutfit(fox, null); // runner shows the original fox, no shells
      scene.add(fox);
      _fox = fox;
      await _buildIntro(scene, fox);

      _camera = PerspectiveCamera(
        fovRadiansY: _Cam.fovDeg * math.pi / 180,
        position: vm.Vector3(0, _Cam.height, _Cam.back),
        target: vm.Vector3(0, _Cam.lookY, _Cam.lookZ),
        fovFar: 300,
      );
      _scene = scene;
      _play('run');
      _music.loadMuted().then((_) {
        if (mounted) _music.start(stage: _game.stage);
      });
      if (mounted) setState(() => _status = '');
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  vm.Vector3 _linear(Color c) => vm.Vector3(
    math.pow(c.r, 2.2).toDouble(),
    math.pow(c.g, 2.2).toDouble(),
    math.pow(c.b, 2.2).toDouble(),
  );

  void _play(String name, {bool loop = true}) {
    final fox = _fox;
    if (fox == null || _clipName == name) return;
    var clip = _clips[name];
    if (clip == null) {
      final a = fox.findAnimationByName(name);
      if (a == null) return;
      clip = fox.createAnimationClip(a)..loop = loop;
      _clips[name] = clip;
    }
    // The player blends EVERY created clip (playing or not) by weight, so a
    // stopped clip must also get weight 0 or the pose is an average of all
    // clips used so far.
    for (final c in _clips.values) {
      c.stop();
      c.weight = 0;
    }
    clip.loop = loop;
    clip.weight = 1;
    clip.playbackTime = 0;
    clip.play();
    _clipName = name;
  }

  Future<void> _buildIntro(Scene scene, Node fox) async {
    try {
      _introAvailable = fox.findAnimationByName(RunnerIntro.clip) != null;
      if (!_introAvailable) return;
      _introEnd = fox.findAnimationByName(RunnerIntro.clip)!.endTime;
      final paw = fox.getChildByName('socket_paw_R');
      if (paw == null) {
        _introAvailable = false;
        return;
      }
      // Spray can on the right paw. Rotated so the nozzle (+Y) points along
      // the fox's forward axis; measured from the intro_spray clip.
      final can = await Node.fromGlbAsset(_canAsset);
      // 1.8x so the can reads from the chase camera (cartoon prop).
      can.localTransform =
          vm.Matrix4.rotationZ(math.pi / 2) *
          vm.Matrix4.diagonal3Values(1.8, 1.8, 1.8) *
          can.localTransform;
      _canBase = can.localTransform.clone();
      can.visible = false;
      paw.add(can);
      _can = can;
      _nozzle = can.getChildByName('socket_nozzle');

      final wallA = _mat(const Color(0xFF8E4B3A), rough: 0.95);
      final wallB = _mat(const Color(0xFFA85A44), rough: 0.95);
      for (var c = 0; c < RunnerIntro.cols; c++) {
        for (var r = 0; r < RunnerIntro.rows; r++) {
          final n = _boxNode(
            RunnerIntro.tile * 0.96,
            RunnerIntro.tile * 0.96,
            RunnerIntro.tileDepth,
            RunnerIntro.wallX(c),
            RunnerIntro.wallY(r),
            RunnerIntro.wallZ,
            (c + r).isEven ? wallA : wallB,
          )..visible = false;
          scene.add(n);
          _wall.add(n);
        }
      }
      const colors = [
        Color(0xFFFF4D6D),
        Color(0xFF3FA0FF),
        Color(0xFFFFD43B),
        Color(0xFF7CFF6B),
      ];
      final mats = [for (final c in colors) _mat(c, rough: 0.6)];
      for (var i = 0; i < 40; i++) {
        final n = _boxNode(0.14, 0.14, 0.14, 0, 0, 0, mats[i % mats.length])
          ..visible = false;
        scene.add(n);
        _sprayNodes.add(n);
        _drops.add(_Drop());
      }
    } catch (e) {
      debugPrint('runner intro disabled: $e');
      _introAvailable = false;
    }
  }

  void _startIntro() {
    _intro = 1;
    if (_can != null) _can!.localTransform = _canBase;
    _can?.visible = true;
    for (final n in _wall) {
      n.visible = true;
    }
    _play(RunnerIntro.clip, loop: false);
  }

  void _endIntro() {
    if (_intro == 2) return;
    _intro = 2;
    _can?.visible = false;
    for (final n in _wall) {
      n.visible = false;
    }
    for (final n in _sprayNodes) {
      n.visible = false;
    }
    for (final d in _drops) {
      d.life = 0;
    }
    final run = _clips['run'];
    if (run != null && run.playing) {
      // Already blended in: keep its phase, drop the intro clip.
      _clips[RunnerIntro.clip]?.stop();
      _clips[RunnerIntro.clip]?.weight = 0;
      run.weight = 1;
      _clipName = 'run';
    } else {
      _clipName = null;
      _play('run');
    }
  }

  void _tickIntro(double dt, Scene scene) {
    if (_intro == 0) {
      if (_introAvailable && !_showHints && !_paused) {
        _startIntro();
      } else if (!_introAvailable) {
        _intro = 2;
      }
    }
    if (_intro != 1) return;
    final clip = _clips[RunnerIntro.clip];
    if (clip == null) {
      _endIntro();
      return;
    }
    final t = clip.playbackTime;
    if (t >= _introEnd - 0.001 || !clip.playing) {
      _endIntro();
      return;
    }
    // Wall wipe: tiles shrink away along a diagonal sweep.
    final prog = RunnerIntro.progress(t);
    for (var c = 0; c < RunnerIntro.cols; c++) {
      for (var r = 0; r < RunnerIntro.rows; r++) {
        final n = _wall[c * RunnerIntro.rows + r];
        final k = RunnerIntro.scale(c, r, prog);
        if (k <= 0) {
          n.visible = false;
        } else if (k < 1) {
          n.localTransform =
              vm.Matrix4.translation(
                vm.Vector3(
                  RunnerIntro.wallX(c),
                  RunnerIntro.wallY(r),
                  RunnerIntro.wallZ,
                ),
              ) *
              vm.Matrix4.diagonal3Values(k, k, k);
        }
      }
    }
    // Run clip blends in over the last [RunnerIntro.blend] seconds.
    if (t >= _introEnd - RunnerIntro.blend) {
      final fox = _fox!;
      var run = _clips['run'];
      if (run == null) {
        final a = fox.findAnimationByName('run');
        if (a != null) {
          run = fox.createAnimationClip(a)..loop = true;
          _clips['run'] = run;
          run.weight = 0;
        }
      }
      if (run != null) {
        if (!run.playing) {
          run.playbackTime = 0;
          run.play();
        }
        final w = ((t - (_introEnd - RunnerIntro.blend)) / RunnerIntro.blend)
            .clamp(0.0, 1.0);
        clip.weight = 1 - w;
        run.weight = w;
        // The run clip has no can: shrink the can away during the blend so it
        // does not visibly pop out of the paw at the switch.
        final cs = math.max(0.001, 1 - w);
        _can?.localTransform = _canBase * vm.Matrix4.diagonal3Values(cs, cs, cs);
      }
    }
    // Spray particles from the nozzle toward the tile being wiped.
    final nozzle = _nozzle;
    final aim = RunnerIntro.target(t);
    if (nozzle != null && aim != null) {
      final to = vm.Vector3(
        (aim.c - (RunnerIntro.cols - 1) / 2) * RunnerIntro.tile,
        (aim.r + 0.5) * RunnerIntro.tile,
        RunnerIntro.wallZ - RunnerIntro.tileDepth / 2,
      );
      final from = nozzle.globalTransform.getTranslation();
      _sprayCarry += dt * 70;
      while (_sprayCarry >= 1) {
        _sprayCarry -= 1;
        final i = _drops.indexWhere((d) => d.life <= 0);
        if (i < 0) break;
        final dir = to - from;
        final dist = dir.length;
        if (dist < 0.05) break;
        dir.scale(1 / dist);
        final d = _drops[i];
        d.pos = from.clone();
        d.vel = dir * 9.0 +
            vm.Vector3(
              (_hash(_frame * 7 + i) - 0.5) * 0.9,
              (_hash(_frame * 13 + i) - 0.5) * 0.9,
              0,
            );
        d.life = math.min(0.55, dist / 9.0 + 0.05);
        d.max = d.life;
      }
    }
    for (var i = 0; i < _drops.length; i++) {
      final d = _drops[i];
      final n = _sprayNodes[i];
      if (d.life <= 0) {
        n.visible = false;
        continue;
      }
      d.life -= dt;
      d.pos += d.vel * dt;
      final k = (d.life / d.max).clamp(0.0, 1.0);
      n.visible = d.life > 0;
      // Fade cubes out as they approach the camera (closeups), so a cube in
      // front of the lens never fills the frame.
      var near = 1.0;
      final cp = _camera?.position;
      if (cp != null) {
        near = ((d.pos - cp).length - 0.6) / 1.4;
        near = near.clamp(0.0, 1.0);
      }
      final sc = math.max(0.001, (0.5 + k) * near);
      n.visible = d.life > 0 && near > 0.02;
      n.localTransform =
          vm.Matrix4.translation(d.pos) * vm.Matrix4.diagonal3Values(sc, sc, sc);
    }
  }

  void _restart() {
    setState(() {
      _game = RunnerGame(seed: DateTime.now().millisecondsSinceEpoch & 0xffff);
      _over = false;
      _resultShown = false;
      _paused = false;
      _appliedStage = -1;
    });
    _play('run');
    _music.start(stage: 0);
  }

  void _applyStage(int stage) {
    if (stage == _appliedStage) return;
    final first = _appliedStage < 0;
    _from = first ? _stages[stage % 4] : _to;
    _to = _stages[stage % 4];
    _stageBlend = _appliedStage < 0 ? 1 : 0;
    _appliedStage = stage;
    if (!first && !_over) _music.start(stage: stage);
  }

  Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  void _blendLook(double dt) {
    if (_stageBlend < 1) _stageBlend = math.min(1, _stageBlend + dt / 1.5);
    final t = _stageBlend;
    _tint(_groundM, _mix(_from.ground, _to.ground, t));
    _tint(_trackM, _mix(_from.track, _to.track, t));
    _tint(_edgeM, _mix(_from.edge, _to.edge, t));
    _tint(_leafM, _mix(_from.leaf, _to.leaf, t));
    _tint(_trunkM, _mix(_from.trunk, _to.trunk, t));
    _tint(_obstacleM, _mix(_from.obstacle, _to.obstacle, t));
    _scene?.fog.color = _linear(_mix(_from.fog, _to.fog, t));
    final top = _mix(_from.skyTop, _to.skyTop, t);
    final mid = _mix(_from.skyMid, _to.skyMid, t);
    final low = _mix(_from.skyLow, _to.skyLow, t);
    if (top != _skyTop || mid != _skyMid || low != _skyLow) {
      _skyTop = top;
      _skyMid = mid;
      _skyLow = low;
    }
  }

  double _hash(int i) {
    final x = math.sin(i * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  int _frame = 0;

  void _onTick(Duration elapsed, double dt) {
    final scene = _scene;
    final cam = _camera;
    final fox = _fox;
    final coins = _coins;
    if (scene == null || cam == null || fox == null || coins == null) return;
    final g = _game;
    _tickIntro(dt, scene);
    if (!_paused && !_over && !_showHints && _intro != 1) g.update(dt);
    final tune = g.tuning;

    _applyStage(g.stage);
    _blendLook(dt);

    // Fox.
    final x = g.lanePos * tune.laneWidth;
    final sideLean = (g.targetLane - g.lanePos) * 0.25;
    // The GLB face is +Z; flutter_scene mirrors Z on import, so the face points
    // at the chase camera (z<0) at yaw 0. yaw pi = back to camera, running away.
    const yaw = math.pi;
    fox.localTransform =
        vm.Matrix4.translation(vm.Vector3(x, g.y + 0.003, -g.crashBack)) *
        vm.Matrix4.rotationY(yaw + sideLean) *
        vm.Matrix4.diagonal3Values(1, g.sliding ? 0.9 : 1, 1);
    if (_intro == 1) {
      // The intro clip owns the pose until it finishes.
    } else if (!g.alive) {
      // Ground crash: tumble (stumble clip). Air crash: bounce off, fall
      // (hit clip). Both play once and hold the last frame on the ground.
      _play(g.crashInAir ? 'hit' : 'stumble', loop: false);
    } else if (g.jumping) {
      _play('jump');
    } else if (g.sliding) {
      _play('slide');
    } else if (g.targetLane != g.lanePos.round() ||
        (g.lanePos - g.targetLane).abs() > 0.05) {
      _play(g.targetLane > g.lanePos ? 'lane_right' : 'lane_left');
    } else {
      _play('run');
    }

    // Camera.
    final cx = x * _Cam.follow;
    cam.position = vm.Vector3(cx, _Cam.height, _Cam.back);
    cam.target = vm.Vector3(cx, _Cam.lookY, _Cam.lookZ);

    // Dashes.
    const dashSpacing = 4.0;
    final shift = g.distance % dashSpacing;
    for (var i = 0; i < _dashes.length; i += 2) {
      final z = (i ~/ 2) * dashSpacing - shift;
      for (var k = 0; k < 2; k++) {
        final l = k == 0 ? -1.0 : 1.0;
        _dashes[i + k].localTransform = vm.Matrix4.translation(
          vm.Vector3(l * 1.05, 0.02, z),
        );
      }
    }

    // Trees.
    final span = RunnerLook.treesPerSide * RunnerLook.treeSpacing;
    for (var i = 0; i < _trees.length; i++) {
      final side = i < RunnerLook.treesPerSide ? -1.0 : 1.0;
      final k = i % RunnerLook.treesPerSide;
      var z = k * RunnerLook.treeSpacing - g.distance;
      z = ((z % span) + span) % span - 8;
      final h = _hash(i);
      final dx = side * (5.8 + h * 3.0);
      final s = 1.0 + h * 0.7;
      _trees[i].localTransform =
          vm.Matrix4.translation(vm.Vector3(dx, 0, z)) *
          vm.Matrix4.diagonal3Values(s, s, s);
    }

    // Obstacles.
    for (final p in _obstacles.values) {
      p.reset();
    }
    for (final o in g.obstacles) {
      final rel = o.at - g.distance;
      if (rel > tune.horizon || rel < -8) continue;
      final n = _obstacles[o.kind]?.take();
      if (n == null) continue;
      n.visible = true;
      final base = vm.Matrix4.translation(
        vm.Vector3(o.lane * tune.laneWidth, 0, rel),
      );
      n.localTransform = o.kind == ObstacleKind.low ? base * _logBase : base;
    }

    // Coins: spin, bob, hide when collected.
    coins.reset();
    for (final c in g.coinList) {
      if (c.taken) continue;
      final rel = c.at - g.distance;
      if (rel > tune.horizon || rel < -8) continue;
      final n = coins.take();
      if (n == null) break;
      n.visible = true;
      n.localTransform =
          vm.Matrix4.translation(
            vm.Vector3(c.lane * tune.laneWidth, c.height, rel),
          ) *
          vm.Matrix4.rotationY(g.elapsed * 4.0 + c.at) *
          vm.Matrix4.diagonal3Values(
            RunnerLook.coinScale,
            RunnerLook.coinScale,
            RunnerLook.coinScale,
          );
    }

    if (!g.alive && !_over) {
      _over = true;
      _music.pause();
      Future<void>.delayed(const Duration(milliseconds: 1400), _finish);
    }
    // HUD refresh a few times per second only.
    _frame++;
    if (_frame % 6 == 0 && mounted) setState(() {});
  }

  final vm.Matrix4 _logBase = vm.Matrix4.identity()
    ..rotateZ(math.pi / 2)
    ..setTranslation(vm.Vector3(0, 0.45, 0));

  Future<void> _finish() async {
    if (!mounted || _resultShown) return;
    _resultShown = true;
    final g = _game;
    final pts = g.walletPoints;
    if (pts > 0) await GameCoins.shared.grant(pts);
    if (!mounted) return;
    await showGameResult(
      context,
      outcome: g.stars >= 1 ? GameOutcome.win : GameOutcome.loss,
      stars: g.stars,
      points: pts,
      theme: ResultTheme.fox,
      onRematch: _restart,
    );
    if (mounted && _over && _resultShown) {
      // Dialog closed without a rematch: stay on the finished screen.
      setState(() {});
    }
  }

  Future<void> _dismissHints() async {
    setState(() => _showHints = false);
    final p = await SharedPreferences.getInstance();
    await p.setBool(_hintsKey, true);
  }

  void _onPanStart(DragStartDetails d) {
    _dragX = 0;
    _dragY = 0;
    _swiped = false;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_swiped || _paused || _over) return;
    if (_intro == 1) {
      _swiped = true;
      _endIntro();
      return;
    }
    _dragX += d.delta.dx;
    _dragY += d.delta.dy;
    final ax = _dragX.abs(), ay = _dragY.abs();
    if (math.max(ax, ay) < RunnerLook.swipePixels) return;
    _swiped = true;
    final g = _game;
    if (ax > ay) {
      final right = (_dragX > 0) != _flipSwipe;
      right ? g.moveRight() : g.moveLeft();
    } else if (_dragY < 0) {
      g.jump();
    } else {
      g.slide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    final cam = _camera;
    final g = _game;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_skyTop, _skyMid, _skyLow],
                stops: const [0, 0.38, 0.62],
              ),
            ),
          ),
          if (scene != null && cam != null)
            GestureDetector(
              key: const Key('runner_gesture'),
              behavior: HitTestBehavior.opaque,
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              child: SceneView(scene, camera: cam, onTick: _onTick),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error != null ? 'فشل تحميل الـ3D:\n$_error' : _status,
                  key: const Key('runner_status'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          SafeArea(child: _hud(g)),
          if (_showHints) _hints(),
          if (_paused) _pauseMenu(),
        ],
      ),
    );
  }

  Widget _glass(Widget child, {EdgeInsets? pad}) => Container(
    padding: pad ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0x990E1030),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x2AFFFFFF)),
    ),
    child: child,
  );

  Widget _hud(RunnerGame g) {
    final stage = _stages[g.stage % 4];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  key: const Key('runner_pause'),
                  onTap: () => setState(() => _paused = true),
                  child: _glass(
                    const Icon(Icons.pause_rounded, color: Colors.white),
                    pad: const EdgeInsets.all(8),
                  ),
                ),
                _glass(
                  Column(
                    children: [
                      const Text(
                        'النتيجة',
                        style: TextStyle(
                          color: Color(0xFFC9C3E6),
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        '${g.score}',
                        key: const Key('runner_score'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                _glass(
                  Row(
                    children: [
                      Text(
                        '${g.coins}',
                        key: const Key('runner_coins'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.monetization_on_rounded,
                        color: Color(0xFFFFD55A),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _glass(
              Text(
                '${g.meters} م · ${stage.name}',
                key: const Key('runner_distance'),
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
              pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hints() => GestureDetector(
    key: const Key('runner_hints'),
    behavior: HitTestBehavior.opaque,
    onTap: _dismissHints,
    child: Container(
      color: const Color(0xAA000000),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.swipe_rounded, color: Colors.white, size: 56),
          SizedBox(height: 14),
          Text(
            'اسحب يمين أو يسار لتغيير المسار\nاسحب لفوق للقفز · اسحب لتحت للانزلاق',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 16, height: 1.7),
          ),
          SizedBox(height: 18),
          Text(
            'المس الشاشة للبدء',
            style: TextStyle(color: Color(0xFFFFD55A), fontSize: 13),
          ),
        ],
      ),
    ),
  );

  Widget _pauseMenu() => Container(
    color: const Color(0xCC000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          key: const Key('runner_resume'),
          onPressed: () => setState(() => _paused = false),
          child: const Text('كمّل'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('runner_flip_swipe'),
          onPressed: () => setState(() => _flipSwipe = !_flipSwipe),
          child: Text(
            _flipSwipe ? 'السحب معكوس (اضغط للتصحيح)' : 'اعكس اتجاه السحب',
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('runner_music_toggle'),
          onPressed: () async {
            await _music.setMuted(!_music.muted, stage: _game.stage);
            if (mounted) setState(() {});
          },
          child: Text(_music.muted ? 'شغّل الموسيقى' : 'كتم الموسيقى'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('runner_quit'),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('خروج'),
        ),
      ],
    ),
  );
}
