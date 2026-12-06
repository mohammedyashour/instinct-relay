import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Hidden developer spike: proves flutter_scene (Flutter GPU) can load a rigged
/// glTF, play its skeletal clips and attach socket items on a real phone.
/// Entry: long-press the Games page title. Not a shipping feature.
class Spike3dPage extends StatefulWidget {
  const Spike3dPage({super.key});

  @override
  State<Spike3dPage> createState() => _Spike3dPageState();
}

class _Spike3dPageState extends State<Spike3dPage> {
  static const foxAsset = 'assets/models/phoenix_fox_hunyuan_rigged_v1.glb';
  static const foxFallbackAsset = 'assets/models/phoenix_fox_v0.glb';
  static const capAsset = 'assets/models/item_cap_blue_star_blockout.glb';
  static const glassesAsset =
      'assets/models/item_sunglasses_aviator_blockout.glb';
  static const clipsToCycle = [
    'idle',
    'run',
    'jump',
    'slide',
    'celebrate',
    'dab',
    'safina',
    'floss',
    'dabke',
    'lane_left',
    'lane_right',
  ];

  Scene? _scene;
  Node? _fox;
  vm.Matrix4? _foxBase;
  double _yaw = 0;

  // Item placement relative to the fox sockets, measured from the real mesh
  // (head skull top y~0.72, head width ~0.29, eyes y~0.55, face front z~0.18).
  // v3 GLBs are fitted to the real mesh: no extra offsets (kept as tunables).
  // Tunable: move/scale the item node, never the mesh.
  static final vm.Vector3 capOffset = vm.Vector3.zero();
  static const double capScale = 1.0;
  static final vm.Vector3 glassesOffset = vm.Vector3.zero();
  static const double glassesScale = 1.0;
  static const double dragRadiansPerPixel = 0.012;

  void _applyYaw() {
    final fox = _fox;
    final base = _foxBase;
    if (fox == null || base == null) return;
    fox.localTransform = vm.Matrix4.rotationY(_yaw) * base;
  }

  PerspectiveCamera? _camera;
  String _status = 'جاري تهيئة محرك الـ3D…';
  String? _error;
  final List<String> _log = [];
  List<String> _clipNames = const [];
  final Map<String, AnimationClip> _clips = {};
  AnimationClip? _current;
  String? _currentName;
  Node? _cap;
  Node? _glasses;
  final Map<String, Node> _extras = {};
  double _fps = 0;
  int _frames = 0;
  double _acc = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _note(String m) {
    _log.add(m);
  }

  Future<void> _init() async {
    try {
      await Scene.initializeStaticResources();
      _note('محرك الـGPU: تم تهيئة الموارد');
      final scene = Scene();
      Node fox;
      try {
        fox = await Node.fromGlbAsset(
          foxAsset,
          onWarning: (w) => _note('تحذير glTF: $w'),
        );
        _note('الثعلب: Hunyuan المرقّع v1');
      } catch (e) {
        _note('فشل Hunyuan ($e)، أستخدم النسخة المؤقتة v0');
        fox = await Node.fromGlbAsset(
          foxFallbackAsset,
          onWarning: (w) => _note('تحذير glTF: $w'),
        );
      }
      scene.add(fox);
      final names = [for (final a in fox.parsedAnimations) a.name];
      _note('الموديل تحمّل: ${names.length} كليب');
      final bounds = fox.combinedWorldBounds;
      final cam = bounds != null
          ? PerspectiveCamera.framing(
              bounds,
              direction: vm.Vector3(0, 0.15, -1),
              margin: 1.4,
            )
          : PerspectiveCamera(
              position: vm.Vector3(0, 0.5, -3),
              target: vm.Vector3(0, 0.45, 0),
            );
      if (!mounted) return;
      setState(() {
        _scene = scene;
        _fox = fox;
        _foxBase = fox.localTransform.clone();
        _camera = cam;
        _clipNames = names;
        _status = 'جاهز';
      });
      if (names.contains('idle')) _play('idle');
    } catch (e, st) {
      _note('خطأ: $e');
      debugPrint('spike3d: $e\n$st');
      if (mounted) {
        setState(() {
          _error = '$e';
          _status = 'فشل التحميل';
        });
      }
    }
  }

  void _play(String name) {
    final fox = _fox;
    if (fox == null) return;
    try {
      _current?.stop();
      var clip = _clips[name];
      if (clip == null) {
        final anim = fox.findAnimationByName(name);
        if (anim == null) {
          _note('الكليب غير موجود: $name');
          setState(() {});
          return;
        }
        clip = fox.createAnimationClip(anim)..loop = true;
        _clips[name] = clip;
      }
      // Every created clip is blended by weight even when stopped.
      for (final c in _clips.values) {
        c.stop();
        c.weight = 0;
      }
      clip.weight = 1;
      clip.playbackTime = 0;
      clip.play();
      _syncCape(name);
      setState(() {
        _current = clip;
        _currentName = name;
      });
    } catch (e) {
      _note('فشل تشغيل $name: $e');
      setState(() {});
    }
  }

  Future<void> _toggleItem(
    String asset,
    List<String> socketNames,
    bool isCap,
  ) async {
    final fox = _fox;
    if (fox == null) return;
    final existing = isCap ? _cap : _glasses;
    try {
      if (existing != null) {
        existing.detach();
        setState(() => isCap ? _cap = null : _glasses = null);
        return;
      }
      final item = await Node.fromGlbAsset(
        asset,
        onWarning: (w) => _note('تحذير glTF: $w'),
      );
      Node? socket;
      for (final n in socketNames) {
        socket = fox.getChildByName(n);
        if (socket != null) {
          _note('السوكت لقيته: $n');
          break;
        }
      }
      if (socket == null) {
        _note('ما لقيت سوكت من: ${socketNames.join(', ')} - ركّبته على الجذر');
      }
      if (socket != null) {
        final off = isCap ? capOffset : glassesOffset;
        final sc = isCap ? capScale : glassesScale;
        item.localTransform =
            vm.Matrix4.translation(off) *
            item.localTransform *
            vm.Matrix4.diagonal3Values(sc, sc, sc);
      }
      (socket ?? fox).add(item);
      setState(() => isCap ? _cap = item : _glasses = item);
    } catch (e) {
      _note('فشل تركيب العنصر: $e');
      setState(() {});
    }
  }

  final Map<String, AnimationClip> _capeClips = {};
  AnimationClip? _capeCurrent;

  /// Drives the cape's baked cloth clip on the same clock as the fox clip:
  /// cloth_jump with the jump clips, cloth_idle otherwise.
  void _syncCape(String foxClip) {
    final cape = _extras['cape'];
    if (cape == null) return;
    final want = (foxClip == 'jump' || foxClip == 'jump_land')
        ? 'cloth_jump'
        : 'cloth_idle';
    _capeCurrent?.stop();
    var c = _capeClips[want];
    if (c == null) {
      final a = cape.findAnimationByName(want);
      if (a == null) {
        _note('الشال: ما في كليب $want');
        return;
      }
      c = cape.createAnimationClip(a)..loop = true;
      _capeClips[want] = c;
    }
    for (final o in _capeClips.values) {
      o.stop();
      o.weight = 0;
    }
    c.weight = 1;
    c.playbackTime = 0;
    c.play();
    _capeCurrent = c;
  }

  Future<void> _toggleExtra(
    String key,
    String asset,
    List<String> socketNames,
    String clip,
  ) async {
    final fox = _fox;
    if (fox == null) return;
    try {
      final old = _extras.remove(key);
      if (old != null) {
        if (key == 'cape') {
          _capeCurrent?.stop();
          _capeClips.clear();
          _capeCurrent = null;
        }
        old.detach();
        setState(() {});
        return;
      }
      final item = await Node.fromGlbAsset(
        asset,
        onWarning: (w) => _note('تحذير glTF: $w'),
      );
      Node? socket;
      for (final n in socketNames) {
        socket = fox.getChildByName(n);
        if (socket != null) break;
      }
      _note(socket == null ? '$key: بلا سوكت، على الجذر' : '$key: سوكت OK');
      (socket ?? fox).add(item);
      if (key == 'cape') {
        _extras[key] = item;
        _syncCape(_currentName ?? 'idle');
        setState(() {});
        return;
      }
      final anim = item.findAnimationByName(clip);
      if (anim == null) {
        _note('$key: ما في كليب $clip');
      } else {
        item.createAnimationClip(anim)
          ..loop = true
          ..play();
      }
      _extras[key] = item;
      setState(() {});
    } catch (e) {
      _note('فشل $key: $e');
      setState(() {});
    }
  }

  void _onTick(Duration elapsed, double dt) {
    _frames++;
    _acc += dt;
    if (_acc >= 0.5) {
      final fps = _frames / _acc;
      _frames = 0;
      _acc = 0;
      if (mounted) setState(() => _fps = fps);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scene = _scene;
    final cam = _camera;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  RoundBackButton(onTap: () => Navigator.of(context).pop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'تجربة 3D (Spike)',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    'FPS ${_fps.toStringAsFixed(0)}',
                    key: const Key('spike_fps'),
                    style: TextStyle(
                      color: p.emerald,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: scene != null && cam != null
                    ? GestureDetector(
                        key: const Key('spike_drag'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragUpdate: (d) {
                          _yaw += d.delta.dx * dragRadiansPerPixel;
                          _applyYaw();
                        },
                        onDoubleTap: () {
                          _yaw = 0;
                          _applyYaw();
                        },
                        child: SceneView(scene, camera: cam, onTick: _onTick),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _error != null
                                ? 'فشل تحميل الـ3D:\n$_error'
                                : _status,
                            key: const Key('spike_status'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
              ),
            ),
            Text(
              'الكليب الحالي: ${_currentName ?? '-'}  ·  $_status',
              key: const Key('spike_current'),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final name in clipsToCycle)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('spike_clip_$name'),
                        label: Text(name),
                        selected: _currentName == name,
                        onSelected: _clipNames.contains(name)
                            ? (_) => _play(name)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('spike_cap'),
                      onPressed: _fox == null
                          ? null
                          : () => _toggleItem(capAsset, const [
                              'socket_head_top',
                              'socket_head',
                            ], true),
                      child: Text(_cap == null ? 'ركّب القبعة' : 'شيل القبعة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('spike_glasses'),
                      onPressed: _fox == null
                          ? null
                          : () => _toggleItem(glassesAsset, const [
                              'socket_eyes',
                              'socket_face',
                            ], false),
                      child: Text(
                        _glasses == null ? 'ركّب النظارة' : 'شيل النظارة',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Row(
                children: [
                  for (final e in const [
                    [
                      'cape',
                      'assets/models/item_cape_hero_blockout.glb',
                      'socket_back',
                      'cloth_idle',
                      'الشال',
                    ],
                    [
                      'scarf',
                      'assets/models/item_scarf_striped_blockout.glb',
                      'socket_neck',
                      'cloth_idle',
                      'الوشاح',
                    ],
                    [
                      'coin',
                      'assets/models/item_coin_fox_blockout.glb',
                      '',
                      'coin_spin',
                      'العملة',
                    ],
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: OutlinedButton(
                          key: Key('spike_${e[0]}'),
                          onPressed: _fox == null
                              ? null
                              : () => _toggleExtra(e[0], e[1], [e[2]], e[3]),
                          child: Text(e[4]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 70,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  Text(
                    _log.reversed.take(6).join('\n'),
                    key: const Key('spike_log'),
                    style: TextStyle(color: p.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
