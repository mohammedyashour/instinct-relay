import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/sfx.dart';

void main() {
  test('every sfx key maps to a real asset file', () {
    for (final e in Sfx.assets.entries) {
      expect(
        File('assets/${e.value}').existsSync(),
        isTrue,
        reason: '${e.key}: assets/${e.value} missing',
      );
    }
  });

  test('per-game identities exist', () {
    for (final prefix in ['xo', 'chess', 'bingo', 'mem']) {
      expect(
        Sfx.assets.keys.any((k) => k.startsWith(prefix)),
        isTrue,
        reason: '$prefix has no sound identity',
      );
    }
    for (final shared in ['win', 'loss', 'draw']) {
      expect(Sfx.hasSound(shared), isTrue);
    }
  });
}
