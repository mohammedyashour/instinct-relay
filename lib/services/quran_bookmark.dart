import 'package:shared_preferences/shared_preferences.dart';

class QuranBookmark {
  const QuranBookmark(this.surah, this.ayah);
  final int surah, ayah;
  static const _key = 'quran.last_ayah.v1';

  static Future<QuranBookmark?> read() async {
    final raw = (await SharedPreferences.getInstance())
        .getString(_key)
        ?.split(':');
    if (raw == null || raw.length != 2) return null;
    final surah = int.tryParse(raw[0]), ayah = int.tryParse(raw[1]);
    if (surah == null ||
        surah < 1 ||
        surah > 114 ||
        ayah == null ||
        ayah < 1 ||
        ayah > 286)
      return null;
    return QuranBookmark(surah, ayah);
  }

  Future<void> save() async {
    final ok = await (await SharedPreferences.getInstance()).setString(
      _key,
      '$surah:$ayah',
    );
    if (!ok) throw StateError('Reading position not saved');
  }
}

class QuranFavorites {
  static const _key = 'quran.favorite_surahs.v1';
  static Future<Set<int>> read() async =>
      ((await SharedPreferences.getInstance()).getStringList(_key) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .where((n) => n >= 1 && n <= 114)
          .toSet();
  static Future<void> set(int surah, bool favorite) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await read();
    if (favorite) {
      all.add(surah);
    } else {
      all.remove(surah);
    }
    if (!await prefs.setStringList(_key, all.map((n) => '$n').toList()))
      throw StateError('Favorites not saved');
  }
}

/// Automatic progress is separate from the user's explicit bookmark. The most
/// recent reading/listening event wins; an old install falls back to its mark.
class QuranResume {
  const QuranResume(this.surah, this.ayah, {this.reciter});
  final int surah, ayah;
  final String? reciter;
  static const _key = 'quran.resume.v1';
  static Future<void> _pending = Future<void>.value();

  static Future<QuranResume?> read() async {
    await _pending;
    final raw = (await SharedPreferences.getInstance())
        .getString(_key)
        ?.split(':');
    if (raw != null && raw.length == 3) {
      final surah = int.tryParse(raw[0]), ayah = int.tryParse(raw[1]);
      if (surah != null &&
          surah >= 1 &&
          surah <= 114 &&
          ayah != null &&
          ayah >= 1 &&
          ayah <= 286) {
        return QuranResume(
          surah,
          ayah,
          reciter: raw[2].isEmpty ? null : raw[2],
        );
      }
    }
    final mark = await QuranBookmark.read();
    return mark == null ? null : QuranResume(mark.surah, mark.ayah);
  }

  Future<void> save() {
    final encoded = '$surah:$ayah:${reciter ?? ''}';
    final next = _pending.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_key) != encoded &&
          !await prefs.setString(_key, encoded)) {
        throw StateError('Reading progress not saved');
      }
    });
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }
}
