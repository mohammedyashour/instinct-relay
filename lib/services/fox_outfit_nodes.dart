import 'package:flutter_scene/scene.dart';

/// Outfit shells live inside the fox GLB as separate mesh nodes named
/// `item_outfit_<costume>` (e.g. item_outfit_explorer). Exactly one shell is
/// visible at a time; every other shell, and all of them for the original
/// look, are hidden. Without this a merged GLB would show every outfit.
const kOutfitNodePrefix = 'item_outfit_';

/// Shows only the shell for [outfit] (a costume name such as `explorer`, or
/// null / 'none' for the original fox) and hides all other `item_outfit_*`
/// nodes under [root]. Returns how many shell nodes were found. Nodes that
/// are not shells are never touched.
int applyFoxOutfit(Node root, String? outfit) {
  final want = (outfit == null || outfit == 'none')
      ? null
      : '$kOutfitNodePrefix$outfit';
  var found = 0;
  void walk(Node n) {
    if (n.name.startsWith(kOutfitNodePrefix)) {
      found++;
      n.visible = n.name == want;
      return; // a shell's children follow the shell
    }
    for (final c in n.children) {
      walk(c);
    }
  }

  walk(root);
  return found;
}
