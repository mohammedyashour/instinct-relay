import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/quran_audio.dart';

// Use an explicit client for the local test server, regardless of whether
// another Flutter test has installed its normal HTTP-blocking override.
class _LoopbackHttp extends HttpOverrides {}

void main() {
  test('matches catalog editions and bounds chapter numbers', () {
    expect(QuranReciter.catalog.map((c) => c.audio(112).path), [
      '/audio/mishary-alafasy/r1/112.mp3',
      '/audio/abdulbasit-abdulsamad/r3/112.mp3',
      '/audio/mahmoud-husary/r1/112.mp3',
      '/audio/muhammad-minshawi/r1/112.mp3',
    ]);
    expect(() => QuranReciter.catalog.first.audio(0), throwsRangeError);
  });

  test(
    'downloads, reopens with server off, and removes offline audio',
    () async {
      final folder = await Directory.systemTemp.createTemp('relay-recitation-');
      final listener = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final client = _LoopbackHttp().createHttpClient(null)
        ..findProxy = (_) => 'DIRECT';
      addTearDown(() async {
        client.close(force: true);
        await listener.close(force: true);
        await folder.delete(recursive: true);
      });
      const bytes = [73, 68, 51, 3, 0, 0, 42];
      listener.listen((request) async {
        request.response.headers.contentType = ContentType('audio', 'mpeg');
        request.response.contentLength = bytes.length;
        request.response.add(bytes);
        await request.response.close();
      });
      final store = QuranAudioStore(directory: () async => folder);
      final reader = QuranReciter.catalog.first;
      final progress = <double?>[];
      final sizes = <int?>[];
      final uri = Uri.http('127.0.0.1:${listener.port}', '/sample');
      await expectLater(
        store.download(
          reader,
          1,
          client: client,
          progress: progress.add,
          testUri: uri,
          availableBytes: () async => bytes.length - 1,
        ),
        throwsA(isA<QuranAudioStorageFull>()),
      );
      expect(await store.saved(reader, 1), isNull);
      expect(progress, isEmpty);
      await store.download(
        reader,
        1,
        client: client,
        progress: progress.add,
        testUri: uri,
        availableBytes: () async => bytes.length + 100,
        expectedBytes: sizes.add,
      );
      expect(sizes, [bytes.length]);
      expect(progress.last, 1);
      await listener.close(force: true);
      final restarted = QuranAudioStore(directory: () async => folder);
      expect(await (await restarted.saved(reader, 1))!.readAsBytes(), bytes);
      expect(await restarted.saved(QuranReciter.catalog.last, 1), isNull);
      await restarted.remove(reader, 1);
      expect(await restarted.saved(reader, 1), isNull);
    },
  );
}
