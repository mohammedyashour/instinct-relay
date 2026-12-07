import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/fox_outfit_nodes.dart';

void main() {
  Node tree() {
    final root = Node(name: 'root');
    final body = Node(name: 'fox_body');
    final hat = Node(name: 'item_outfit_knight_helmet');
    final explorer = Node(name: 'item_outfit_explorer');
    final knight = Node(name: 'item_outfit_knight');
    final inner = Node(name: 'hat_part');
    knight.add(inner);
    root
      ..add(body)
      ..add(explorer)
      ..add(knight)
      ..add(hat);
    return root;
  }

  Node find(Node r, String n) => r.getChildByName(n)!;

  test('only the chosen shell is visible', () {
    final r = tree();
    expect(applyFoxOutfit(r, 'explorer'), 3);
    expect(find(r, 'item_outfit_explorer').visible, isTrue);
    expect(find(r, 'item_outfit_knight').visible, isFalse);
    expect(find(r, 'fox_body').visible, isTrue);
  });

  test('null and none hide every shell, body untouched', () {
    for (final o in <String?>[null, 'none']) {
      final r = tree();
      applyFoxOutfit(r, 'explorer');
      applyFoxOutfit(r, o);
      expect(find(r, 'item_outfit_explorer').visible, isFalse);
      expect(find(r, 'item_outfit_knight').visible, isFalse);
      expect(find(r, 'fox_body').visible, isTrue);
    }
  });

  test('switching shells and a missing shell name', () {
    final r = tree();
    applyFoxOutfit(r, 'knight');
    expect(find(r, 'item_outfit_knight').visible, isTrue);
    applyFoxOutfit(r, 'explorer');
    expect(find(r, 'item_outfit_knight').visible, isFalse);
    expect(find(r, 'item_outfit_explorer').visible, isTrue);
    applyFoxOutfit(r, 'wizard');
    expect(find(r, 'item_outfit_explorer').visible, isFalse);
  });
}
