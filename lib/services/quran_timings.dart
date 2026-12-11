import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'quran_audio.dart';

const _origins = {
  'mishary-alafasy/r1': ('server8.mp3quran.net', 'afs'),
  'abdulbasit-abdulsamad/r3': ('server7.mp3quran.net', 'basit'),
  'mahmoud-husary/r1': ('server13.mp3quran.net', 'husr'),
  'muhammad-minshawi/r1': ('server10.mp3quran.net', 'minsh'),
};

class QuranTiming {
  const QuranTiming(this.ayah, this.startMs, this.endMs);
  final int ayah;
  final int startMs;
  final int endMs;
}

class QuranTimedTrack {
  const QuranTimedTrack(
    this.uri,
    this.entries,
    this.durationMs,
    this.metadata,
    this.raw,
  );
  final Uri uri;
  final List<QuranTiming> entries;
  final int durationMs;
  final Map<String, dynamic> metadata, raw;

  int? at(Duration position) {
    final ms = position.inMilliseconds;
    for (final e in entries) {
      if (ms < e.startMs) break;
      if (ms < e.endMs) return e.ayah > 0 ? e.ayah : null;
    }
    return null;
  }

  Duration? startOf(int ayah) {
    for (final e in entries) {
      if (e.ayah == ayah) return Duration(milliseconds: e.startMs);
    }
    return null;
  }
}

QuranTimedTrack? validateQuranTiming(
  QuranReciter reciter,
  int surah,
  int count,
  Map<String, dynamic> metadata,
  Map<String, dynamic> timing,
) {
  final origin = _origins['${reciter.slug}/${reciter.edition}'];
  if (origin == null ||
      metadata['surah'] != surah ||
      timing['surah'] != surah ||
      timing['complete'] != true)
    return null;
  final uri = Uri.https(
    origin.$1,
    '/${origin.$2}/${surah.toString().padLeft(3, '0')}.mp3',
  );
  final files = metadata['files'];
  final original = files is Map ? files['original'] : null;
  if (original is! Map || original['url'] != uri.toString()) return null;
  final duration = metadata['duration_ms'];
  final rows = timing['ayahs'];
  if (duration is! int || duration <= 0 || rows is! List) return null;
  final result = <QuranTiming>[];
  var expected = 1;
  var lastEnd = 0;
  for (final row in rows) {
    if (row is! List || row.length != 3 || row.any((x) => x is! int))
      return null;
    final ayah = row[0] as int, start = row[1] as int, end = row[2] as int;
    if (start < lastEnd || end <= start || end > duration + 1000) return null;
    if (ayah <= 0) {
      if (expected != 1 || ayah < -1 || (ayah == 0 && surah == 1)) return null;
    } else if (ayah != expected++) {
      return null;
    }
    result.add(QuranTiming(ayah, start, end));
    lastEnd = end;
  }
  if (expected != count + 1) return null;
  return QuranTimedTrack(
    uri,
    List.unmodifiable(result),
    duration,
    metadata,
    timing,
  );
}

class QuranTimingSource {
  static Future<QuranTimedTrack?> online(
    QuranReciter reciter,
    int surah,
    int count,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final root =
          '/v4/recitations/${reciter.slug}/${reciter.edition}/surahs/$surah';
      final data = await Future.wait([
        _data(client, Uri.https('api.mp3quran.net', root)),
        _data(client, Uri.https('api.mp3quran.net', '$root/ayah-timings')),
      ]).timeout(const Duration(seconds: 6));
      return validateQuranTiming(reciter, surah, count, data[0], data[1]);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>> _data(HttpClient client, Uri url) async {
    final request = await client.getUrl(url)
      ..followRedirects = false;
    final reply = await request.close();
    if (reply.statusCode != 200)
      throw const HttpException('Missing reciter timing');
    final buffer = <int>[];
    await for (final chunk in reply) {
      if (buffer.length + chunk.length > 65536)
        throw const FormatException('Timing response too large');
      buffer.addAll(chunk);
    }
    final text = utf8.decode(buffer);
    return (jsonDecode(text) as Map<String, dynamic>)['data']
        as Map<String, dynamic>;
  }

  static Future<void> bindDownloaded(File file, QuranTimedTrack track) async {
    final hash = await sha256.bind(file.openRead()).first;
    final tmp = File('${file.path}.timings.part');
    await tmp.writeAsString(
      jsonEncode({
        'sha256': '$hash',
        'metadata': track.metadata,
        'timing': track.raw,
      }),
      flush: true,
    );
    await tmp.rename('${file.path}.timings');
  }

  static Future<QuranTimedTrack?> offline(
    File file,
    QuranReciter reciter,
    int surah,
    int count,
  ) async {
    try {
      final sidecar = File('${file.path}.timings');
      if (!await sidecar.exists() || await sidecar.length() > 65536)
        return null;
      final data =
          jsonDecode(await sidecar.readAsString()) as Map<String, dynamic>;
      if ('${await sha256.bind(file.openRead()).first}' != data['sha256'])
        return null;
      return validateQuranTiming(
        reciter,
        surah,
        count,
        data['metadata'],
        data['timing'],
      );
    } catch (_) {
      return null;
    }
  }
}
