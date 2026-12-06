import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/runner/runner_intro.dart';

void main() {
  test('no tile is wiped before the spray starts, all gone by the end', () {
    for (var c = 0; c < RunnerIntro.cols; c++) {
      for (var r = 0; r < RunnerIntro.rows; r++) {
        expect(RunnerIntro.scale(c, r, RunnerIntro.progress(0.9)), 1);
        expect(RunnerIntro.scale(c, r, RunnerIntro.progress(2.15)), closeTo(0, 1e-9));
      }
    }
  });

  test('sweep is monotonic left to right and top/bottom lag is small', () {
    for (var r = 0; r < RunnerIntro.rows; r++) {
      for (var c = 1; c < RunnerIntro.cols; c++) {
        expect(RunnerIntro.key(c, r) > RunnerIntro.key(c - 1, r), isTrue);
      }
    }
    // The last tile to go is the far corner, and a tile never hangs alone:
    // when the first tile of the last column starts, the rest of the wall
    // is already shrinking or gone.
    final last = RunnerIntro.key(RunnerIntro.cols - 1, RunnerIntro.rows - 1);
    expect(last, closeTo(RunnerIntro.sweepEnd, 1e-9));
    var gone = 0;
    final p = last - RunnerIntro.shrink;
    for (var c = 0; c < RunnerIntro.cols; c++) {
      for (var r = 0; r < RunnerIntro.rows; r++) {
        if (RunnerIntro.scale(c, r, p) < 1) gone++;
      }
    }
    expect(gone, greaterThan(RunnerIntro.cols * RunnerIntro.rows * 0.8));
  });

  test('spray window is 1.0 to 2.15 and the aim stays on the wall', () {
    expect(RunnerIntro.spraying(0.9), isFalse);
    expect(RunnerIntro.spraying(1.5), isTrue);
    expect(RunnerIntro.spraying(2.2), isFalse);
    expect(RunnerIntro.target(0.5), isNull);
    for (var t = 1.0; t <= 2.15; t += 0.05) {
      final a = RunnerIntro.target(t)!;
      expect(a.c >= 0 && a.c <= RunnerIntro.cols - 1, isTrue);
      expect(a.r >= 0 && a.r <= RunnerIntro.rows - 1, isTrue);
    }
  });

  test('wall fits the road and sits ahead of the fox', () {
    expect(RunnerIntro.wallX(0).abs(), lessThan(4.2));
    expect(RunnerIntro.wallZ, greaterThan(2));
    expect(RunnerIntro.blend, inInclusiveRange(0.2, 0.3));
  });
}
