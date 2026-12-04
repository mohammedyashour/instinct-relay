import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/relay_api.dart';
import 'palettes.dart';

/// Holds the chosen theme mode (auto/light/dark) and colour palette and saves
/// both on the device. Emerald + system mode is the default.
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  static const _kMode = 'ui_theme_mode';
  static const _kPalette = 'ui_palette';

  ThemeMode _mode = ThemeMode.system;
  String _paletteId = 'emerald';
  bool _hasSavedMode = false;

  ThemeMode get mode => _mode;
  String get paletteId => _paletteId;
  bool get hasSavedMode => _hasSavedMode;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = prefs.getString(_kMode);
      final pal = prefs.getString(_kPalette);
      _hasSavedMode = m != null;
      _mode = _parse(m) ?? _mode;
      if (pal != null && _validPalettes.contains(pal)) _paletteId = pal;
      notifyListeners();
    } catch (_) {}
  }

  static ThemeMode? _parse(String? raw) => switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => null,
      };

  /// Applies a mode that came from the server dashboard, only when the user
  /// never picked one on this device.
  void applyRemoteMode(String? raw) {
    final target = _parse(raw);
    if (_hasSavedMode || target == null || target == _mode) return;
    _mode = target;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    _hasSavedMode = true;
    notifyListeners();
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    try {
      (await SharedPreferences.getInstance()).setString(_kMode, raw);
    } catch (_) {}
    RelayApi.preference('ui_theme', raw).catchError((_) => false);
  }

  static final _validPalettes = relayPaletteOptions.map((o) => o.id).toSet();

  Future<void> setPalette(String id) async {
    if (!_validPalettes.contains(id) || id == _paletteId) return;
    _paletteId = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString(_kPalette, id);
    } catch (_) {}
  }

  void toggleLightDark(Brightness current) =>
      setMode(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
}
