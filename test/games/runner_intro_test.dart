import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/runner/runner_intro.dart';

void main() {
  test('wipe is zero before 1.0s and complete at 2.15s', () {
    expect(RunnerIntro.wiped(0.5), 0);
    expect(RunnerIntro.wiped(1.0), 0);
    expect(RunnerIntro.wiped(2.15), RunnerIntro.cols * RunnerIntro.rows);
    expect(RunnerIntro.wiped(2.9), RunnerIntro.cols * RunnerIntro.rows);
  });

  test('wipe is monotonic and spray window is 1.0 to 2.15', () {
    var prev = 0;
    for (var t = 0.0; t <= 3.0; t += 0.05) {
      final w = RunnerIntro.wiped(t);
      expect(w >= prev, isTrue);
      prev = w;
    }
    expect(RunnerIntro.spraying(0.9), isFalse);
    expect(RunnerIntro.spraying(1.5), isTrue);
    expect(RunnerIntro.spraying(2.2), isFalse);
    expect(RunnerIntro.target(0.5), isNull);
    expect(RunnerIntro.target(1.5), isNotNull);
  });

  test('order covers every tile exactly once', () {
    final o = RunnerIntro.order();
    expect(o.length, RunnerIntro.cols * RunnerIntro.rows);
    expect(o.toSet().length, o.length);
    expect(o.every((i) => i >= 0 && i < o.length), isTrue);
  });

  test('wall fits the road and sits ahead of the fox', () {
    expect(RunnerIntro.wallX(0).abs(), lessThan(4.2));
    expect(RunnerIntro.wallX(RunnerIntro.cols - 1).abs(), lessThan(4.2));
    expect(RunnerIntro.wallZ, greaterThan(2));
  });
}
