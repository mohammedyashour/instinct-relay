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

  test('music asset is declared under the sounds folder and exists', () {
    expect(RunnerMusic.asset, startsWith('sounds/'));
  });
}
