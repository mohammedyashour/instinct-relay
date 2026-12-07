import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/fanak_wardrobe.dart';
import 'package:instinct_relay/services/game_coins.dart';

void main() {
  test('every costume has exactly one meta entry', () {
    final seen = kFanakCostumes.map((c) => c.costume).toList();
    expect(seen.toSet().length, seen.length);
    for (final c in FanakCostume.values) {
      expect(seen, contains(c), reason: '${c.name} missing from catalogue');
    }
  });

  test('3D outfit names match the shell node names in the fox GLB', () {
    // Shell nodes are item_outfit_<costume.name>; see fox_outfit_nodes.dart.
    for (final n in [
      'explorer',
      'knight',
      'chef',
      'construction',
      'sailor',
      'graduation',
    ]) {
      expect(FanakCostume.values.map((c) => c.name), contains(n));
    }
  });

  test('new outfits have a price and a rarity', () {
    for (final c in [
      FanakCostume.chef,
      FanakCostume.construction,
      FanakCostume.sailor,
      FanakCostume.graduation,
    ]) {
      final m = kFanakCostumes.firstWhere((x) => x.costume == c);
      expect(m.pointsCost, greaterThan(0));
      expect(m.rarity, rarityForPrice(m.pointsCost));
    }
  });
}
