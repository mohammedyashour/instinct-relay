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
