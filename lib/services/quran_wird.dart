import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QuranWird {
  const QuranWird(this.target, this.pages, this.ayahs, this.markedPages);
  final int target;
  final bool pages;
  final Set<String> ayahs;
  final Set<String> markedPages;
  int get count => pages ? markedPages.length : ayahs.length;
  static const _target = 'quran.wird.target';
  static const _pages = 'quran.wird.pages';
  static const _day = 'quran.wird.day';
  static const _ayahs = 'quran.wird.ayahs';
  static const _markedPages = 'quran.wird.marked_pages';
  static DateTime Function() now = DateTime.now;
  static String day(DateTime t) => '${t.year}-${t.month}-${t.day}';
  static Future<void>? _queue;

  static Future<QuranWird> read() async {
    if (_queue case final pending?) await pending;
    final p = await SharedPreferences.getInstance();
    final today = p.getString(_day) == day(now());
    final pages = p.getBool(_pages) ?? false;
    return QuranWird(
      p.getInt(_target) ?? 0,
      pages,
      today ? (p.getStringList(_ayahs) ?? []).toSet() : {},
      today ? (p.getStringList(_markedPages) ?? []).toSet() : {},
    );
  }

  static Future<void> goal(int target, bool pages) async {
    if (target < 1 || target > (pages ? 604 : 6236))
      throw RangeError('Invalid goal');
    final p = await SharedPreferences.getInstance();
    if (!await p.setBool(_pages, pages) || !await p.setInt(_target, target)) {
      throw StateError('Goal not saved');
    }
  }

  static Future<bool> mark(int surah, int ayah, [int? through]) async {
    Future<bool> write() async {
      final p = await SharedPreferences.getInstance();
      if ((p.getInt(_target) ?? 0) == 0) return false;
      final today = day(now());
      final same = p.getString(_day) == today;
      final ayahs = same ? (p.getStringList(_ayahs) ?? []).toSet() : <String>{};
      final pages = same
          ? (p.getStringList(_markedPages) ?? []).toSet()
          : <String>{};
      final pageMode = p.getBool(_pages) ?? false;
      var changed = false;
      if (pageMode) {
        changed = pages.add('${await pageOf(surah, ayah)}');
      } else {
        for (var n = ayah; n <= (through ?? ayah); n++) {
          changed = ayahs.add('$surah:$n') || changed;
        }
      }
      if (!await p.setStringList(_ayahs, ayahs.toList()) ||
          !await p.setStringList(_markedPages, pages.toList()) ||
          !await p.setString(_day, today))
        throw StateError('Progress not saved');
      return changed;
    }

    final result = _queue?.then((_) => write()) ?? write();
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    final queued = _queue;
    unawaited(
      queued!.whenComplete(() {
        if (identical(_queue, queued)) _queue = null;
      }),
    );
    return result;
  }

  static Future<List<dynamic>>? _starts;
  static Future<int> pageOf(int surah, int ayah) async {
    final rows = await (_starts ??= rootBundle
        .loadString('assets/quran/page-starts-tanzil-v1.json')
        .then((s) => jsonDecode(s) as List));
    var lo = 0, hi = rows.length;
    while (lo < hi) {
      final m = (lo + hi) ~/ 2;
      final row = rows[m] as List;
      final s = row[0] as int, a = row[1] as int;
      if (s < surah || (s == surah && a <= ayah)) {
        lo = m + 1;
      } else {
        hi = m;
      }
    }
    return lo;
  }
}

class QuranWirdReminder {
  const QuranWirdReminder(this.enabled, this.minutes, this.canNotify);
  final bool enabled, canNotify;
  final int? minutes;
  static const _bridge = MethodChannel('com.instinct.relay/app');
  static QuranWirdReminder? _parse(Map? data) {
    if (data == null) return null;
    final minutes = data['minutes'] as int? ?? -1;
    return QuranWirdReminder(
      data['enabled'] == true,
      minutes < 0 ? null : minutes,
      data['canNotify'] == true,
    );
  }

  static Future<QuranWirdReminder?> read() async {
    try {
      return _parse(await _bridge.invokeMapMethod('quranWirdState'));
    } on MissingPluginException {
      return null;
    }
  }

  static Future<QuranWirdReminder?> set(bool enabled, int? minutes) async =>
      _parse(
        await _bridge.invokeMapMethod('quranWirdSet', {
          'enabled': enabled,
          'minutes': minutes ?? -1,
        }),
      );
  static Future<void> permissions() =>
      _bridge.invokeMethod('quranWirdNotificationSettings');
}
