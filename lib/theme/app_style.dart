import 'package:flutter/material.dart';

/// Selectable app styles (visual skins) on top of the colour palette.
///
/// - `new`: the v219 redesign (default) - PNG nav art, sky backdrop.
/// - `classic`: the pre-redesign look - Material SVG icons, plain surfaces.
/// - `glass`: frosted-glass skin - glass backdrop, translucent cards, glass nav art.
/// - `snow`: winter ice skin - snowy backdrop, frost overlay, icy nav art and heroes.
class AppStyleOption {
  const AppStyleOption(this.id, this.label);
  final String id;
  final String label;
}

const appStyleOptions = <AppStyleOption>[
  AppStyleOption('new', 'الجديد'),
  AppStyleOption('classic', 'كلاسيكي'),
  AppStyleOption('glass', 'زجاجي'),
  AppStyleOption('snow', 'ثلجي'),
];

abstract final class AppStyles {
  static const String defaultId = 'new';

  /// Classic ships the original flat SVG icons; the others use the designer
  /// PNG art (`nav_<name>[_<style>]_<on|off>.png`).
  static bool usesPngNavIcons(String styleId) => styleId != 'classic';

  static String navIcon(String styleId, String name, bool active) {
    final suffix = active ? 'on' : 'off';
    return switch (styleId) {
      'glass' || 'snow' =>
        'assets/images/design/nav_${name}_${styleId}_$suffix.png',
      _ => 'assets/images/design/nav_${name}_$suffix.png',
    };
  }

  /// Full-screen backdrop art for glass/snow, null for the plain gradient.
  static String? background(String styleId, bool dark) {
    final m = dark ? 'dark' : 'light';
    return switch (styleId) {
      'glass' => 'assets/images/design/style_glass_bg_$m.png',
      'snow' => 'assets/images/design/style_snow_bg_$m.png',
      _ => null,
    };
  }

  static String? pickerThumb(String styleId) => switch (styleId) {
        'glass' => 'assets/images/design/style_picker_glass.png',
        'snow' => 'assets/images/design/style_picker_snow.png',
        _ => null,
      };

  static const String glassNavBar =
      'assets/images/design/style_glass_navbar.png';
  static const String snowFrost =
      'assets/images/design/style_snow_frost_texture.png';
  static const String glassGlint =
      'assets/images/design/style_glass_highlight_overlay_glint.png';

  /// Hero art that has an icy variant for the snow style.
  static String hero(String styleId, String base) {
    if (styleId != 'snow') return 'assets/images/design/$base.png';
    const icy = {
      'fox_avatar_circle': 'hero_icy_fox',
      'ph_orb_idle': 'hero_icy_orb',
      'podium': 'hero_icy_podium',
      'crown_hero': 'hero_icy_crown',
      'star_gold': 'hero_icy_star',
    };
    return 'assets/images/design/${icy[base] ?? base}.png';
  }

  /// Snow header accents (snowflakes/ice crystals).
  static const snowAccents = [
    'assets/images/design/style_snow_snowflake_1.png',
    'assets/images/design/style_snow_snowflake_2.png',
    'assets/images/design/style_snow_snowflake_3.png',
  ];

  /// Cards go translucent over the scenic backdrops.
  static double surfaceOpacity(String styleId, bool dark) => switch (styleId) {
        'glass' => dark ? 0.45 : 0.62,
        'snow' => dark ? 0.55 : 0.78,
        _ => 1.0,
      };
}

extension AppStyleThemeX on BuildContext {
  /// Current style id from the nearest [AppStyleScope].
  String get appStyleId => AppStyleScope.of(this);
}

/// Inherited lookup without importing the controller everywhere.
class AppStyleScope extends InheritedWidget {
  const AppStyleScope({super.key, required this.styleId, required super.child});

  final String styleId;

  static String of(BuildContext context) {
    final w = context.dependOnInheritedWidgetOfExactType<AppStyleScope>();
    return w?.styleId ?? AppStyles.defaultId;
  }

  @override
  bool updateShouldNotify(AppStyleScope oldWidget) =>
      styleId != oldWidget.styleId;
}
