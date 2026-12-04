import 'package:flutter/material.dart';

import 'palettes.dart';

/// Shared motion & design constants aligned with responsive UI timing (< 300ms).
abstract final class RelayMotion {
  static const Duration press = Duration(milliseconds: 130);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 240);
  static const Curve easeOut = Cubic(0.23, 1.0, 0.32, 1.0);
  static const Curve easeInOut = Cubic(0.77, 0.0, 0.175, 1.0);
}

@immutable
class RelayPalette extends ThemeExtension<RelayPalette> {
  const RelayPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceAlt,
    required this.emerald,
    required this.emeraldDeep,
    required this.emeraldGlow,
    required this.mintSoft,
    required this.amber,
    required this.amberSoft,
    required this.indigo,
    required this.danger,
    required this.ink,
    required this.muted,
    required this.line,
    required this.heroStart,
    required this.heroMid,
    required this.heroEnd,
    required this.prayerBg,
    required this.isDark,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceAlt;
  final Color emerald;
  final Color emeraldDeep;
  final Color emeraldGlow;
  final Color mintSoft;
  final Color amber;
  final Color amberSoft;
  final Color indigo;
  final Color danger;
  final Color ink;
  final Color muted;
  final Color line;
  final Color heroStart;
  final Color heroMid;
  final Color heroEnd;
  final Color prayerBg;
  final bool isDark;

  static const light = RelayPalette(
    canvas: Color(0xFFEEF5F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE3F2EB),
    emerald: Color(0xFF0E6B53),
    emeraldDeep: Color(0xFF063D30),
    emeraldGlow: Color(0xFF179B74),
    mintSoft: Color(0xFFE1F3EB),
    amber: Color(0xFFE38B30),
    amberSoft: Color(0xFFFFF1E0),
    indigo: Color(0xFF3B82F6),
    danger: Color(0xFFC83E38),
    ink: Color(0xFF10201B),
    muted: Color(0xFF5F756C),
    line: Color(0xFFE0ECE6),
    heroStart: Color(0xFF063D30),
    heroMid: Color(0xFF0D6B52),
    heroEnd: Color(0xFF148E6C),
    prayerBg: Color(0xFF074234),
    isDark: false,
  );

  static const dark = RelayPalette(
    canvas: Color(0xFF0A120F),
    surface: Color(0xFF121F1A),
    surfaceAlt: Color(0xFF192A23),
    emerald: Color(0xFF28C692),
    emeraldDeep: Color(0xFF093126),
    emeraldGlow: Color(0xFF3FE0AB),
    mintSoft: Color(0xFF14352A),
    amber: Color(0xFFF2A44D),
    amberSoft: Color(0xFF2D2114),
    indigo: Color(0xFF8C97F0),
    danger: Color(0xFFF06C66),
    ink: Color(0xFFECF5F0),
    muted: Color(0xFF8EA59A),
    line: Color(0xFF1E322A),
    heroStart: Color(0xFF0F4436),
    heroMid: Color(0xFF0C362B),
    heroEnd: Color(0xFF07211A),
    prayerBg: Color(0xFF13221C),
    isDark: true,
  );

  @override
  RelayPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceAlt,
    Color? emerald,
    Color? emeraldDeep,
    Color? emeraldGlow,
    Color? mintSoft,
    Color? amber,
    Color? amberSoft,
    Color? indigo,
    Color? danger,
    Color? ink,
    Color? muted,
    Color? line,
    Color? heroStart,
    Color? heroMid,
    Color? heroEnd,
    Color? prayerBg,
    bool? isDark,
  }) {
    return RelayPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      emerald: emerald ?? this.emerald,
      emeraldDeep: emeraldDeep ?? this.emeraldDeep,
      emeraldGlow: emeraldGlow ?? this.emeraldGlow,
      mintSoft: mintSoft ?? this.mintSoft,
      amber: amber ?? this.amber,
      amberSoft: amberSoft ?? this.amberSoft,
      indigo: indigo ?? this.indigo,
      danger: danger ?? this.danger,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      heroStart: heroStart ?? this.heroStart,
      heroMid: heroMid ?? this.heroMid,
      heroEnd: heroEnd ?? this.heroEnd,
      prayerBg: prayerBg ?? this.prayerBg,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  RelayPalette lerp(ThemeExtension<RelayPalette>? other, double t) {
    if (other is! RelayPalette) return this;
    return RelayPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      emeraldDeep: Color.lerp(emeraldDeep, other.emeraldDeep, t)!,
      emeraldGlow: Color.lerp(emeraldGlow, other.emeraldGlow, t)!,
      mintSoft: Color.lerp(mintSoft, other.mintSoft, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      indigo: Color.lerp(indigo, other.indigo, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroMid: Color.lerp(heroMid, other.heroMid, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      prayerBg: Color.lerp(prayerBg, other.prayerBg, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension RelayThemeContext on BuildContext {
  RelayPalette get palette =>
      Theme.of(this).extension<RelayPalette>() ?? RelayPalette.light;
}

ThemeData buildRelayTheme(Brightness brightness, {String paletteId = 'emerald'}) {
  final isDark = brightness == Brightness.dark;
  final p = paletteFor(paletteId, brightness);
  final scheme = ColorScheme.fromSeed(
    seedColor: p.emerald,
    brightness: brightness,
    surface: p.surface,
    primary: p.emerald,
    secondary: p.amber,
    error: p.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: p.line, width: 1),
      ),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? p.surfaceAlt : p.emeraldDeep,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: TextStyle(color: p.muted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: p.emerald, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.emerald,
        foregroundColor: isDark ? const Color(0xFF06251C) : Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.emerald,
        side: BorderSide(color: p.line, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
  );
}
