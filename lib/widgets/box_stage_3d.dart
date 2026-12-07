import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../services/box_sequence.dart';

typedef BoxNodeLoader = Future<Node> Function(String asset);

/// Live 3D mystery box driven by [elapsedMs] (ms since the tap, null = idle).
/// Falls back to [fallback] while loading or when the GPU/model is missing.
///
/// Glow note: glTF has no additive mode and flutter_scene's mesh materials
/// have no public additive switch, so the glow node keeps its authored alpha
/// blend and its own clip scale-fade; it is visible during the opening only.
class BoxStage3D extends StatefulWidget {
  const BoxStage3D({
    super.key,
    required this.asset,
    required this.elapsedMs,
    required this.fallback,
    this.size = 240,
    this.extraTaps = 0,
    this.loader,
  });

  final String asset;
  final ValueListenable<int?> elapsedMs;
  final Widget fallback;
  final double size;

  /// Taps during the rattle: each one shakes the box harder (the beats).
  final int extraTaps;
  final BoxNodeLoader? loader;

  @override
  State<BoxStage3D> createState() => _BoxStage3DState();
}

class _BoxStage3DState extends State<BoxStage3D> {
  Scene? _scene;
  Node? _box;
  Node? _gift;
  Node? _glow;
  PerspectiveCamera? _camera;
  vm.Matrix4? _base;
  AnimationClip? _open;
  bool _failed = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    widget.elapsedMs.addListener(_tick);
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      await Scene.initializeStaticResources();
      final scene = Scene();
      final box = await (widget.loader ?? (a) => Node.fromGlbAsset(a))(
        widget.asset,
      );
      final gift = box.getChildByName(BoxNodes.gift);
      final glow = box.getChildByName(BoxNodes.glow);
      gift?.visible = false;
      glow?.visible = false;
      scene.add(box);
      final b = box.combinedWorldBounds;
      final cam = b != null
          ? PerspectiveCamera.framing(
              b,
              direction: vm.Vector3(0, 0.35, -1),
              margin: 1.5,
            )
          : PerspectiveCamera(
              position: vm.Vector3(0, 0.6, -3),
              target: vm.Vector3(0, 0.3, 0),
            );
      if (_disposed || !mounted) return;
      setState(() {
        _scene = scene;
        _box = box;
        _gift = gift;
        _glow = glow;
        _base = box.localTransform.clone();
        _camera = cam;
      });
      _tick();
    } catch (e) {
      debugPrint('BoxStage3D fallback: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _tick() {
    final box = _box;
    final base = _base;
    if (box == null || base == null) return;
    final ms = widget.elapsedMs.value;
    final phase = boxPhaseAt(ms);
    final shake = (ms != null && phase == BoxPhase.rattle)
        ? rattleAngleAt(ms, extraTaps: widget.extraTaps)
        : 0.0;
    final opening = phase == BoxPhase.opening || phase == BoxPhase.reveal;
    if (_open == null && opening) {
      final anim = box.findAnimationByName(BoxNodes.openClip);
      if (anim != null) {
        _open = box.createAnimationClip(anim)
          ..loop = false
          ..weight = 1
          ..playbackTime = 0
          ..play();
      }
    }
    if (!opening) {
      box.localTransform = vm.Matrix4.rotationZ(shake) * base;
    }
    _gift?.visible = opening;
    // The clip scales the glow to 0 itself; never hide it early in code.
    _glow?.visible = opening;
  }

  @override
  void dispose() {
    _disposed = true;
    widget.elapsedMs.removeListener(_tick);
    _open?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    final cam = _camera;
    final ready = !_failed && scene != null && cam != null;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ready
          ? SceneView(scene, camera: cam, key: const Key('box_stage_3d'))
          : Center(
              key: const Key('box_stage_fallback'),
              child: widget.fallback,
            ),
    );
  }
}
