import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../services/fox_attachments.dart';
import '../services/fox_outfit_nodes.dart';
import '../services/fanak_wardrobe.dart';
import 'fanak_mascot.dart';

/// Temporary dance/mood to fox-clip mapping until dedicated clips arrive.
abstract final class FoxClipMap {
  static const dance = <FanakDance, String>{
    FanakDance.idle: 'idle',
    FanakDance.happyBounce: 'celebrate',
    FanakDance.wave: 'listen',
    FanakDance.dabke: 'dabke',
    FanakDance.groove: 'floss',
    FanakDance.victory: 'celebrate',
    FanakDance.spin: 'safina',
    FanakDance.backflip: 'jump',
  };
  static const mood = <FanakMood, String>{
    FanakMood.happy: 'idle',
    FanakMood.cheer: 'celebrate',
    FanakMood.sleepy: 'sleep',
    FanakMood.sad: 'think',
  };

  static String forState(FanakDance d, FanakMood m) =>
      d != FanakDance.idle ? (dance[d] ?? 'idle') : (mood[m] ?? 'idle');
}

typedef FoxNodeLoader = Future<Node> Function(String asset);

/// Live 3D fox. Falls back to [fallback] (the 2D mascot) while loading or when
/// the GPU / model is unavailable.
class FoxStage3D extends StatefulWidget {
  const FoxStage3D({
    super.key,
    required this.fallback,
    this.dance = FanakDance.idle,
    this.mood = FanakMood.happy,
    this.attachmentIds = const {},
    this.outfit,
    this.animate = true,
    this.size = 220,
    this.enabled = true,
    this.loader,
  });

  static const foxAsset = 'assets/models/phoenix_fox_hunyuan_rigged_v1.glb';

  final Widget fallback;
  final FanakDance dance;
  final FanakMood mood;
  final Set<String> attachmentIds;

  /// Costume name whose `item_outfit_<name>` shell is shown (null = original).
  final String? outfit;
  final bool animate;
  final double size;

  /// Turn off to force the 2D fallback (tests, low-end switch).
  final bool enabled;

  /// Test seam for loading GLBs.
  final FoxNodeLoader? loader;

  @override
  State<FoxStage3D> createState() => _FoxStage3DState();
}

class _FoxStage3DState extends State<FoxStage3D> {
  Scene? _scene;
  Node? _fox;
  PerspectiveCamera? _camera;
  vm.Matrix4? _base;
  double _yaw = 0;
  bool _failed = false;
  bool _disposed = false;
  final Map<String, AnimationClip> _clips = {};
  String? _clipName;
  final Map<String, Node> _mounted = {};
  final Set<String> _loading = {};

  @override
  void initState() {
    super.initState();
    if (widget.enabled) unawaited(_init());
  }

  Future<Node> _load(String asset) =>
      (widget.loader ?? (a) => Node.fromGlbAsset(a))(asset);

  Future<void> _init() async {
    try {
      await Scene.initializeStaticResources();
      final scene = Scene();
      final fox = await _load(FoxStage3D.foxAsset);
      applyFoxOutfit(fox, widget.outfit); // before the first frame
      scene.add(fox);
      final bounds = fox.combinedWorldBounds;
      final cam = bounds != null
          ? PerspectiveCamera.framing(
              bounds,
              direction: vm.Vector3(0, 0.15, -1),
              margin: 1.2, // was 1.4: tighter framing so the fox fills the box
            )
          : PerspectiveCamera(
              position: vm.Vector3(0, 0.5, -3),
              target: vm.Vector3(0, 0.45, 0),
            );
      if (_disposed || !mounted) return;
      setState(() {
        _scene = scene;
        _fox = fox;
        _base = fox.localTransform.clone();
        _camera = cam;
      });
      _syncClip();
      _syncAttachments();
    } catch (e) {
      debugPrint('FoxStage3D fallback to 2D: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(FoxStage3D old) {
    super.didUpdateWidget(old);
    if (old.dance != widget.dance ||
        old.mood != widget.mood ||
        old.animate != widget.animate) {
      _syncClip();
    }
    if (old.attachmentIds != widget.attachmentIds) _syncAttachments();
    if (old.outfit != widget.outfit && _fox != null) {
      applyFoxOutfit(_fox!, widget.outfit);
    }
  }

  String get _wantedClip =>
      widget.animate ? FoxClipMap.forState(widget.dance, widget.mood) : 'idle';

  void _syncClip() {
    final fox = _fox;
    if (fox == null) return;
    final name = _wantedClip;
    var clip = _clips[name];
    if (clip == null) {
      final anim =
          fox.findAnimationByName(name) ?? fox.findAnimationByName('idle');
      if (anim == null) return;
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
    _clipName = name;
    _syncCloth();
  }

  final Map<String, Map<String, AnimationClip>> _cloth = {};

  void _syncCloth() {
    final jump = _clipName == 'jump' || _clipName == 'jump_land';
    _mounted.forEach((id, node) {
      final spec = FoxAttachments.byId(id);
      if (spec == null) return;
      String? want = jump ? spec.jumpClip : spec.idleClip;
      if (spec.syncWithFoxClip) {
        want = node.findAnimationByName(_clipName ?? 'idle') != null
            ? _clipName
            : 'idle';
      }
      if (want == null) return;
      final map = _cloth.putIfAbsent(id, () => {});
      var c = map[want];
      if (c == null) {
        final a = node.findAnimationByName(want);
        if (a == null) return;
        c = node.createAnimationClip(a)..loop = true;
        map[want] = c;
      }
      for (final o in map.values) {
        o.stop();
        o.weight = 0;
      }
      c.weight = 1;
      c.playbackTime = 0;
      c.play();
    });
  }

  Future<void> _syncAttachments() async {
    final fox = _fox;
    if (fox == null) return;
    final want = widget.attachmentIds
        .where((i) => FoxAttachments.byId(i) != null)
        .toSet();
    for (final id in _mounted.keys.toList()) {
      if (!want.contains(id)) {
        _mounted.remove(id)?.detach();
        _cloth.remove(id);
      }
    }
    for (final id in want) {
      if (_mounted.containsKey(id) || !_loading.add(id)) continue;
      final spec = FoxAttachments.byId(id)!;
      try {
        final item = await _load(spec.asset);
        if (_disposed || !widget.attachmentIds.contains(id)) continue;
        Node? socket;
        for (final n in spec.sockets) {
          socket = fox.getChildByName(n);
          if (socket != null) break;
        }
        final s = spec.scale;
        item.localTransform =
            vm.Matrix4.translation(spec.offsetVector) *
            item.localTransform *
            vm.Matrix4.diagonal3Values(s, s, s);
        (socket ?? fox).add(item);
        _mounted[id] = item;
        _syncCloth();
      } catch (e) {
        debugPrint('FoxStage3D attachment $id skipped: $e');
      } finally {
        _loading.remove(id);
      }
    }
  }

  void _applyYaw() {
    final fox = _fox;
    final base = _base;
    if (fox == null || base == null) return;
    fox.localTransform = vm.Matrix4.rotationY(_yaw) * base;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final c in _clips.values) {
      c.stop();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    final cam = _camera;
    final ready = widget.enabled && !_failed && scene != null && cam != null;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ready
          ? GestureDetector(
              key: const Key('fox_stage_3d'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) {
                _yaw += d.delta.dx * 0.012;
                _applyYaw();
              },
              onDoubleTap: () {
                _yaw = 0;
                _applyYaw();
              },
              child: SceneView(scene, camera: cam),
            )
          : Center(
              key: const Key('fox_stage_fallback'),
              child: widget.fallback,
            ),
    );
  }
}
