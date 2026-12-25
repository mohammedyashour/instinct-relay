import 'dart:async';
import 'dart:io';

import 'relay_api.dart';

class QuranReciter {
  const QuranReciter(this.name, this.slug, this.edition);
  final String name;
  final String slug;
  final String edition;

  static const catalog = [
    QuranReciter('مشاري العفاسي', 'mishary-alafasy', 'r1'),
    QuranReciter('عبد الباسط عبد الصمد', 'abdulbasit-abdulsamad', 'r3'),
    QuranReciter('محمود خليل الحصري', 'mahmoud-husary', 'r1'),
    QuranReciter('محمد صديق المنشاوي', 'muhammad-minshawi', 'r1'),
  ];

  Uri audio(int surah) {
    if (surah < 1 || surah > 114) throw RangeError.range(surah, 1, 114);
    return Uri.https(
      'cdn.mp3quran.net',
      '/audio/$slug/$edition/${surah.toString().padLeft(3, '0')}.mp3',
    );
  }
}

class QuranAudioStorageFull implements Exception {
  const QuranAudioStorageFull();
}

class QuranAudioStore {
  QuranAudioStore({Future<Directory> Function()? directory})
    : _directory = directory ?? _appDirectory;

  final Future<Directory> Function() _directory;
  static const maxBytes = 250 * 1024 * 1024;

  static Future<Directory> _appDirectory() async {
    final path = await RelayApi.filesDir();
    if (path.isEmpty) throw const FileSystemException('App files unavailable');
    return Directory('$path/quran_audio');
  }

  Future<File> _file(QuranReciter reciter, int surah) async {
    final dir = await _directory();
    final key = reciter.audio(surah).pathSegments.skip(1).join('-');
    return File('${dir.path}/$key');
  }

  Future<File?> saved(QuranReciter reciter, int surah) async {
    final f = await _file(reciter, surah);
    return await f.exists() && await f.length() > 0 ? f : null;
  }

  Future<void> remove(QuranReciter reciter, int surah) async {
    final file = await _file(reciter, surah);
    if (await file.exists()) await file.delete();
    final timings = File('${file.path}.timings');
    if (await timings.exists()) await timings.delete();
  }

  Future<File> download(
    QuranReciter reciter,
    int surah, {
    required HttpClient client,
    required void Function(double?) progress,
    Uri? testUri,
    Uri? audioUri,
    Future<int?> Function()? availableBytes,
    void Function(int?)? expectedBytes,
  }) async {
    final file = await _file(reciter, surah);
    await file.parent.create(recursive: true);
    final scratch = await file.parent.createTemp('.download-');
    final temp = File('${scratch.path}/audio.part');
    try {
      final request = await client
          .getUrl(testUri ?? audioUri ?? reciter.audio(surah))
          .timeout(const Duration(seconds: 20));
      request.followRedirects = false;
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final count = response.contentLength;
      if (response.statusCode != HttpStatus.ok ||
          response.headers.contentType?.mimeType != 'audio/mpeg' ||
          count == 0 ||
          count > maxBytes) {
        throw const HttpException('Unexpected recitation response');
      }
      final free = await availableBytes?.call();
      if (free != null && (free <= 0 || (count > 0 && count > free))) {
        throw const QuranAudioStorageFull();
      }
      expectedBytes?.call(count > 0 ? count : null);
      var downloaded = 0;
      final sink = await temp.open(mode: FileMode.write);
      try {
        await for (final bytes in response.timeout(
          const Duration(seconds: 25),
        )) {
          downloaded += bytes.length;
          if (free != null && downloaded > free) {
            throw const QuranAudioStorageFull();
          }
          if (downloaded > maxBytes || (count >= 0 && downloaded > count)) {
            throw const HttpException('Recitation exceeds expected size');
          }
          await sink.writeFrom(bytes);
          progress(count > 0 ? downloaded / count : null);
        }
      } finally {
        await sink.close();
      }
      if (downloaded == 0 || (count >= 0 && downloaded != count)) {
        throw const HttpException('Incomplete recitation');
      }
      return await temp.rename(file.path);
    } finally {
      await scratch.delete(recursive: true);
    }
  }
}
