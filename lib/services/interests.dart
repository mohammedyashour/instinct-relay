import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'relay_api.dart';

/// Interests the user picks (sports, tech, cooking...). Stored locally and
/// sent to native with RelayApi.preference('interests', List<String>) so the
/// backend can sync them with the account.
class Interests {
  Interests._();

  static const _key = 'interests';
  static const _doneKey = 'interests_done';

  /// id, Arabic label. Ids are stable keys, labels are display only.
  static const options = <(String, String)>[
    ('sports', 'رياضة'),
    ('tech', 'تقنية'),
    ('cooking', 'طبخ'),
    ('walking', 'مشي'),
    ('reading', 'قراءة'),
    ('travel', 'سفر'),
    ('health', 'صحة'),
    ('faith', 'دين'),
    ('business', 'أعمال'),
    ('learning', 'تعلّم'),
    ('art', 'فن وتصميم'),
    ('family', 'عائلة'),
  ];

  static final ValueNotifier<List<String>> selected = ValueNotifier<List<String>>(const []);

  /// True once the user finished or skipped the interests pages.
  static final ValueNotifier<bool> done = ValueNotifier<bool>(true);

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      selected.value = prefs.getStringList(_key) ?? const [];
      done.value = prefs.getBool(_doneKey) ?? false;
    } catch (_) {}
  }

  /// Merge the account copy from the dashboard when the local copy is empty.
  static void adoptRemote(Object? remote) {
    if (selected.value.isEmpty && remote is List && remote.isNotEmpty) {
      selected.value = [for (final e in remote) e.toString()];
      done.value = true;
    }
  }

  static Future<void> save(List<String> ids, {bool finished = true}) async {
    selected.value = List.unmodifiable(ids);
    if (finished) done.value = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, ids);
      if (finished) await prefs.setBool(_doneKey, true);
    } catch (_) {}
    try {
      await RelayApi.preference('interests', ids);
    } catch (_) {}
  }

  static Future<void> skip() async {
    done.value = true;
    try {
      (await SharedPreferences.getInstance()).setBool(_doneKey, true);
    } catch (_) {}
  }
}
