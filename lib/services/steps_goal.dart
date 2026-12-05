import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'relay_api.dart';

/// The user's daily step goal. Default 5,000, changeable on the Steps page.
/// Stored in the app's own preferences, and mirrored to native under the
/// key 'stepsGoal' so reminders can use the same number.
class StepsGoal {
  StepsGoal._();

  static const defaultGoal = 5000;
  static const minGoal = 1000;
  static const maxGoal = 50000;
  static const _key = 'steps_goal';
  static const _notifyKey = 'steps_goal_notify';

  static final ValueNotifier<int> notifier = ValueNotifier<int>(defaultGoal);

  /// Goal reminders (reached / not reached). On by default, user can turn off.
  static final ValueNotifier<bool> notify = ValueNotifier<bool>(true);

  static int get value => notifier.value;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getInt(_key);
      if (v != null) notifier.value = v.clamp(minGoal, maxGoal);
      notify.value = prefs.getBool(_notifyKey) ?? true;
    } catch (_) {}
  }

  static Future<void> set(int goal) async {
    final g = goal.clamp(minGoal, maxGoal);
    notifier.value = g;
    try {
      await (await SharedPreferences.getInstance()).setInt(_key, g);
    } catch (_) {}
    try {
      await RelayApi.preference('stepsGoal', g);
    } catch (_) {}
  }

  static Future<void> setNotify(bool on) async {
    notify.value = on;
    try {
      await (await SharedPreferences.getInstance()).setBool(_notifyKey, on);
    } catch (_) {}
    try {
      await RelayApi.preference('stepsGoalNotify', on);
    } catch (_) {}
  }
}
