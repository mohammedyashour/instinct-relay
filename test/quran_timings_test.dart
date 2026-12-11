import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/quran_audio.dart';
import 'package:instinct_relay/services/quran_timings.dart';
import 'package:instinct_relay/services/quran_bookmark.dart';
import 'package:shared_preferences/shared_preferences.dart';

final reciter = QuranReciter.catalog.first;
final meta = {
  'surah': 112,
  'duration_ms': 22000,
  'files': {
    'original': {'url': 'https://server8.mp3quran.net/afs/112.mp3'},
  },
};
final times = {
  'surah': 112,
  'complete': true,
  'ayahs': [
    [0, 233, 7110],
    [1, 7200, 9710],
    [2, 10290, 12310],
    [3, 12960, 15576],
    [4, 16060, 20610],
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'uses explicit verse boundaries and never highlights pauses or basmala',
    () {
      final t = validateQuranTiming(reciter, 112, 4, meta, times)!;
      expect(t.at(const Duration(seconds: 2)), isNull);
      expect(t.at(const Duration(milliseconds: 7200)), 1);
      expect(t.at(const Duration(milliseconds: 9710)), isNull);
      expect(t.startOf(3), const Duration(milliseconds: 12960));
    },
  );
  test(
    'rejects incomplete, mixed-reciter, wrong surah and missing verse data',
    () {
      expect(
        validateQuranTiming(reciter, 112, 4, meta, {
          ...times,
          'complete': false,
        }),
        isNull,
      );
      expect(
        validateQuranTiming(QuranReciter.catalog.last, 112, 4, meta, times),
        isNull,
      );
      expect(validateQuranTiming(reciter, 114, 4, meta, times), isNull);
      expect(validateQuranTiming(reciter, 112, 5, meta, times), isNull);
    },
  );
  test(
    'audio cache only exposes timing for the file it was bound to',
    () async {
      final dir = await Directory.systemTemp.createTemp('quran-timing');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/test.mp3');
      await file.writeAsBytes([1, 2, 3]);
      expect(await QuranTimingSource.offline(file, reciter, 112, 4), isNull);
      await QuranTimingSource.bindDownloaded(
        file,
        validateQuranTiming(reciter, 112, 4, meta, times)!,
      );
      expect(
        (await QuranTimingSource.offline(file, reciter, 112, 4))?.startOf(2),
        const Duration(milliseconds: 10290),
      );
      await file.writeAsBytes([3, 2, 1]);
      expect(await QuranTimingSource.offline(file, reciter, 112, 4), isNull);
    },
  );
  test('last ayah is saved and read across bookmark instances', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await QuranBookmark.read(), isNull);
    await const QuranBookmark(112, 3).save();
    final result = await QuranBookmark.read();
    expect((result?.surah, result?.ayah), (112, 3));
  });
}
