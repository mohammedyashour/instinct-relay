import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/runner_music.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mute choice persists and plugin-less calls never throw', () async {
    SharedPreferences.setMockInitialValues({});
    final m = RunnerMusic();
    await m.loadMuted();
    expect(m.muted, isFalse);
    await m.setMuted(true);
    final m2 = RunnerMusic();
    await m2.loadMuted();
    expect(m2.muted, isTrue);
    await m2.start();
    await m2.pause();
    await m2.dispose();
    await m.dispose();
  });

  test('each stage has its own track, cycling every four stages', () {
    expect(RunnerMusic.trackFor(0), 'sounds/runner_bgm_loop.ogg');
    expect(RunnerMusic.trackFor(1), 'sounds/runner_bgm_snow.ogg');
    expect(RunnerMusic.trackFor(2), 'sounds/runner_bgm_rain.ogg');
    expect(RunnerMusic.trackFor(3), 'sounds/runner_bgm_desert.ogg');
    expect(RunnerMusic.trackFor(4), RunnerMusic.trackFor(0));
    for (final t in RunnerMusic.tracks) {
      expect(File('assets/$t').existsSync(), isTrue, reason: t);
    }
  });
}
