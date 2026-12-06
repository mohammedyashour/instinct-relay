import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/dance_sounds.dart';
import 'package:instinct_relay/services/fanak_wardrobe.dart';

void main() {
  test('every non-idle studio dance has a sound effect asset', () {
    for (final meta in kFanakDances) {
      if (meta.dance == FanakDance.idle) continue;
      final asset = DanceSounds.assets[meta.dance.name];
      expect(
        asset,
        isNotNull,
        reason: '${meta.dance.name} is missing a sound effect',
      );
      expect(
        File('assets/$asset').existsSync(),
        isTrue,
        reason: 'assets/$asset does not exist',
      );
    }
  });

  test('idle dance stays silent', () {
    expect(DanceSounds.hasSound(FanakDance.idle.name), isFalse);
  });
}
