import 'package:flutter/material.dart';

import 'palettes.dart';

/// Shared motion & design constants aligned with responsive UI timing (< 300ms).
/// Spacing scale (multiples of 4 dp).
abstract final class RelaySpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
  static const double page = 20;
}

/// Corner radii. Cards follow the reference mockup (26), not a flat 20.
abstract final class RelayRadius {
  static const double sm = 10;
  static const double input = 18;
  static const double button = 14;
  static const double card = 26;
  static const double tile = 22;
  static const double dialog = 26;
  static const double sheet = 28;
  static const double pill = 999;
}

/// Type scale. Set [fontFamily] to 'Tajawal' once the font files are added to
/// pubspec (assets/fonts/Tajawal-*.ttf); until then the system font is used.
abstract final class RelayTypography {
  static const String? fontFamily = null;

  static TextTheme get textTheme => const TextTheme(
        displayLarge: TextStyle(fontFamily: fontFamily, fontSize: 32, height: 1.25, fontWeight: FontWeight.w800),
        displayMedium: TextStyle(fontFamily: fontFamily, fontSize: 28, height: 1.3, fontWeight: FontWeight.w700),
        headlineLarge: TextStyle(fontFamily: fontFamily, fontSize: 24, height: 1.35, fontWeight: FontWeight.w700),
        headlineMedium: TextStyle(fontFamily: fontFamily, fontSize: 20, height: 1.35, fontWeight: FontWeight.w700),
        titleLarge: TextStyle(fontFamily: fontFamily, fontSize: 18, height: 1.4, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(fontFamily: fontFamily, fontSize: 16, height: 1.45, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontFamily: fontFamily, fontSize: 16, height: 1.6, fontWeight: FontWeight.w400),
        bodyMedium: TextStyle(fontFamily: fontFamily, fontSize: 14, height: 1.55, fontWeight: FontWeight.w400),
        bodySmall: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.4, fontWeight: FontWeight.w500),
        labelLarge: TextStyle(fontFamily: fontFamily, fontSize: 14, height: 1.4, fontWeight: FontWeight.w700),
        labelMedium: TextStyle(fontFamily: fontFamily, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600),
        labelSmall: TextStyle(fontFamily: fontFamily, fontSize: 11, height: 1.35, fontWeight: FontWeight.w500),
      );
}

abstract final class RelayMotion {
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration emphasis = Duration(milliseconds: 300);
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

  final textTheme = RelayTypography.textTheme.apply(
    bodyColor: p.ink,
    displayColor: p.ink,
  );
  final onPrimary = isDark ? const Color(0xFF06251C) : Colors.white;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    fontFamily: RelayTypography.fontFamily,
    textTheme: textTheme,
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
        borderRadius: BorderRadius.circular(RelayRadius.card),
        side: isDark ? BorderSide(color: p.line, width: 1) : BorderSide.none,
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
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.headlineMedium,
      contentTextStyle: textTheme.bodyMedium,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RelayRadius.dialog),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.emerald,
        minimumSize: const Size(48, 48),
        textStyle: textTheme.labelLarge,
        shape: const StadiumBorder(),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(48, 48),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? onPrimary : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? p.emerald : p.surfaceAlt,
      ),
      trackOutlineColor: WidgetStateProperty.all(p.line),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? p.emerald : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(onPrimary),
      side: BorderSide(color: p.muted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? p.emerald : p.muted,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.emerald,
      linearTrackColor: p.surfaceAlt,
      circularTrackColor: p.surfaceAlt,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(RelayRadius.sheet)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: TextStyle(color: p.muted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RelayRadius.input),
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RelayRadius.input),
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RelayRadius.input),
        borderSide: BorderSide(color: p.emerald, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.emerald,
        foregroundColor: isDark ? const Color(0xFF06251C) : Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        minimumSize: const Size(48, 50),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.emerald,
        side: BorderSide(color: p.line, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
  );
}
