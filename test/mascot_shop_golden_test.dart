import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/shop.dart';
import 'package:instinct_relay/widgets/fanak_mascot.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('mascot with all shop accessories', (t) async {
    SharedPreferences.setMockInitialValues({
      'shop_owned_v1': [
        'acc_sunglasses',
        'acc_cap',
        'acc_scarf',
        'acc_headphones',
        'acc_backpack',
      ],
      'shop_worn_v1': [
        'acc_sunglasses',
        'acc_cap',
        'acc_scarf',
        'acc_headphones',
        'acc_backpack',
      ],
    });
    await ShopStore.instance.load();
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Center(child: FanakMascot(size: 300, animate: false)),
        ),
      ),
    );
    await t.pump();
    await expectLater(
      find.byType(FanakMascot),
      matchesGoldenFile('goldens/fanak_shop_all.png'),
    );
  });
}
