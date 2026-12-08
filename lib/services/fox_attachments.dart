import 'package:vector_math/vector_math.dart' as vm;

/// One 3D item that can be mounted on a fox socket.
///
/// Data only. Dropping a new accessory in means adding one entry here plus
/// its GLB under assets/models (Backend adds the pubspec line).
class FoxAttachment {
  const FoxAttachment({
    required this.id,
    required this.asset,
    required this.sockets,
    this.offset,
    this.scale = 1.0,
    this.idleClip,
    this.jumpClip,
    this.syncWithFoxClip = false,
  });

  /// Stable item id (shop / wardrobe id).
  final String id;
  final String asset;

  /// Candidate socket node names, first match wins.
  final List<String> sockets;
  final List<double>? offset;
  final double scale;

  /// Optional cloth clips synced with the fox clip.
  final String? idleClip;
  final String? jumpClip;

  /// Item carries clips named like the fox clips (batch 1 cape/scarf): play
  /// the same-named clip, falling back to idle.
  final bool syncWithFoxClip;

  vm.Vector3 get offsetVector => offset == null
      ? vm.Vector3.zero()
      : vm.Vector3(offset![0], offset![1], offset![2]);
}

abstract final class FoxAttachments {
  static const registry = <String, FoxAttachment>{
    'cap_blue_star': FoxAttachment(
      id: 'cap_blue_star',
      asset: 'assets/models/item_cap_blue_star_blockout.glb',
      sockets: ['socket_head_top'],
    ),
    'sunglasses_aviator': FoxAttachment(
      id: 'sunglasses_aviator',
      asset: 'assets/models/item_sunglasses_aviator_blockout.glb',
      sockets: ['socket_eyes'],
    ),
    'cape_hero': FoxAttachment(
      id: 'cape_hero',
      asset: 'assets/models/item_cape_hero_blockout.glb',
      sockets: ['socket_back', 'socket_neck'],
      syncWithFoxClip: true,
    ),
    // Shop wearables (fox v14, socket_head_top, offsets baked in the GLBs).
    'acc_wizard_hat': FoxAttachment(
      id: 'acc_wizard_hat',
      asset: 'assets/models/item_wizard_hat.glb',
      sockets: ['socket_head_top'],
    ),
    'acc_flame_halo': FoxAttachment(
      id: 'acc_flame_halo',
      asset: 'assets/models/item_flame_halo.glb',
      sockets: ['socket_head_top'],
    ),
    'acc_golden_crown': FoxAttachment(
      id: 'acc_golden_crown',
      asset: 'assets/models/item_golden_crown.glb',
      sockets: ['socket_head_top'],
    ),
    'scarf_striped': FoxAttachment(
      id: 'scarf_striped',
      asset: 'assets/models/item_scarf_striped_blockout.glb',
      sockets: ['socket_neck'],
      syncWithFoxClip: true,
    ),
  };

  static FoxAttachment? byId(String id) => registry[id];

  /// Ids that have a real GLB; others keep the 2D look.
  static Set<String> get available => registry.keys.toSet();
}
