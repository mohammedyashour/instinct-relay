import 'fanak_mascot.dart';

/// Habit keys that count for the user (prayer habit only for Muslims).
List<String> fanakHabitKeys(Map<String, dynamic> data) {
  final isMuslim = (data['religion']?.toString() ?? 'muslim') != 'christian';
  return isMuslim ? const ['p', 's', 'g', 'm'] : const ['s', 'g', 'm'];
}

int fanakPoints(Map<String, dynamic> data) =>
    (data['points'] as num?)?.toInt() ?? 0;

FanakMood fanakMoodFor(Map<String, dynamic> data) {
  final keys = fanakHabitKeys(data);
  final habits = data['habits'] is Map
      ? Map<String, dynamic>.from(data['habits'] as Map)
      : <String, dynamic>{};
  var done = 0;
  for (final k in keys) {
    if ((habits[k] as Map?)?['state'] == 1) done++;
  }
  return FanakProgression.inferMood(completedToday: done, totalHabits: keys.length);
}
