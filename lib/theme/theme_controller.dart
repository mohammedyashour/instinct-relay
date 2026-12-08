import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/relay_api.dart';
import 'app_style.dart';
import 'palettes.dart';

/// Holds the chosen theme mode (auto/light/dark) and colour palette and saves
/// both on the device. Emerald + system mode is the default.
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  static const _kMode = 'ui_theme_mode';
  static const _kPalette = 'ui_palette';
  static const _kStyle = 'ui_app_style';

  ThemeMode _mode = ThemeMode.system;
  String _paletteId = 'emerald';
  String _styleId = AppStyles.defaultId;
  bool _hasSavedMode = false;

  ThemeMode get mode => _mode;
  String get paletteId => _paletteId;
  String get styleId => _styleId;
  bool get hasSavedMode => _hasSavedMode;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = prefs.getString(_kMode);
      final pal = prefs.getString(_kPalette);
      final style = prefs.getString(_kStyle);
      _hasSavedMode = m != null;
      _mode = _parse(m) ?? _mode;
      if (pal != null && _validPalettes.contains(pal)) _paletteId = pal;
      if (style != null && _validStyles.contains(style)) _styleId = style;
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

  static final _validStyles = appStyleOptions.map((o) => o.id).toSet();

  Future<void> setStyle(String id) async {
    if (!_validStyles.contains(id) || id == _styleId) return;
    _styleId = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString(_kStyle, id);
    } catch (_) {}
    RelayApi.preference('ui_style', id).catchError((_) => false);
  }

  void toggleLightDark(Brightness current) =>
      setMode(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
}
