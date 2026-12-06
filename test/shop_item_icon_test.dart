import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/widgets/shop_item_icon.dart';

void main() {
  testWidgets('every shop item gets its own icon', (tester) async {
    const ids = [
      'acc_sunglasses',
      'acc_cap',
      'acc_scarf',
      'acc_headphones',
      'acc_backpack',
      'game_memory',
      'coins',
      'discount',
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: RepaintBoundary(
            key: const Key('board'),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final i in ids) ShopItemIcon(itemId: i, size: 110)],
            ),
          ),
        ),
      ),
    );
    for (final i in ids) {
      expect(find.byKey(Key('shop_icon_$i')), findsOneWidget);
    }
    await expectLater(
      find.byKey(const Key('board')),
      matchesGoldenFile('goldens/shop_icons.png'),
    );
  });
}
