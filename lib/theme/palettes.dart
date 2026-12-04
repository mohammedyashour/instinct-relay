import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Selectable colour palettes. The first one is the app default.
class RelayPaletteOption {
  const RelayPaletteOption(this.id, this.label, this.preview);
  final String id;
  final String label;
  final Color preview;
}

const relayPaletteOptions = <RelayPaletteOption>[
  RelayPaletteOption('emerald', 'زمردي', Color(0xFF0E6B53)),
  RelayPaletteOption('ocean', 'أزرق المحيط', Color(0xFF1565A8)),
  RelayPaletteOption('sand', 'رمل ذهبي', Color(0xFF9A6A12)),
  RelayPaletteOption('rose', 'وردي', Color(0xFFB4375E)),
];

/// Palette for [id] in the given brightness. Unknown ids fall back to emerald.
RelayPalette paletteFor(String id, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final base = dark ? RelayPalette.dark : RelayPalette.light;
  switch (id) {
    case 'ocean':
      return dark
          ? base.copyWith(
              canvas: const Color(0xFF0A1118),
              surface: const Color(0xFF111C27),
              surfaceAlt: const Color(0xFF182C3F),
              emerald: const Color(0xFF5AB0F0),
              emeraldDeep: const Color(0xFF0A2540),
              emeraldGlow: const Color(0xFF7CC4F7),
              mintSoft: const Color(0xFF12304A),
              line: const Color(0xFF1D3040),
              muted: const Color(0xFF8BA3B5),
              heroStart: const Color(0xFF0F3A5C),
              heroMid: const Color(0xFF0C2E49),
              heroEnd: const Color(0xFF07192A),
              prayerBg: const Color(0xFF12202C),
            )
          : base.copyWith(
              canvas: const Color(0xFFEFF5FA),
              surfaceAlt: const Color(0xFFE4EFF8),
              emerald: const Color(0xFF1565A8),
              emeraldDeep: const Color(0xFF0B3358),
              emeraldGlow: const Color(0xFF2A8FD6),
              mintSoft: const Color(0xFFE0EEF9),
              line: const Color(0xFFDCE8F2),
              muted: const Color(0xFF5A7084),
              heroStart: const Color(0xFF0B3358),
              heroMid: const Color(0xFF1565A8),
              heroEnd: const Color(0xFF2A8FD6),
              prayerBg: const Color(0xFF0B3A63),
            );
    case 'sand':
      return dark
          ? base.copyWith(
              canvas: const Color(0xFF120E07),
              surface: const Color(0xFF1D1710),
              surfaceAlt: const Color(0xFF2B2314),
              emerald: const Color(0xFFE0A93F),
              emeraldDeep: const Color(0xFF3A2806),
              emeraldGlow: const Color(0xFFF0BE5C),
              mintSoft: const Color(0xFF35290F),
              amber: const Color(0xFF4FC3A1),
              amberSoft: const Color(0xFF14281F),
              ink: const Color(0xFFF6EFE2),
              muted: const Color(0xFFB09E80),
              line: const Color(0xFF3A2F1B),
              heroStart: const Color(0xFF4A3410),
              heroMid: const Color(0xFF392808),
              heroEnd: const Color(0xFF211604),
              prayerBg: const Color(0xFF241A0C),
            )
          : base.copyWith(
              canvas: const Color(0xFFF8F3EA),
              surfaceAlt: const Color(0xFFF4EAD8),
              emerald: const Color(0xFF9A6A12),
              emeraldDeep: const Color(0xFF4F3507),
              emeraldGlow: const Color(0xFFC48A1E),
              mintSoft: const Color(0xFFF7EBD3),
              amber: const Color(0xFF2F8F6F),
              amberSoft: const Color(0xFFE3F3EC),
              ink: const Color(0xFF231A0B),
              muted: const Color(0xFF7A6B54),
              line: const Color(0xFFEBE0CC),
              heroStart: const Color(0xFF4F3507),
              heroMid: const Color(0xFF9A6A12),
              heroEnd: const Color(0xFFC48A1E),
              prayerBg: const Color(0xFF5A3F0A),
            );
    case 'rose':
      return dark
          ? base.copyWith(
              canvas: const Color(0xFF140A0E),
              surface: const Color(0xFF1F1117),
              surfaceAlt: const Color(0xFF2E1822),
              emerald: const Color(0xFFF07B9F),
              emeraldDeep: const Color(0xFF3D0F22),
              emeraldGlow: const Color(0xFFF59BB7),
              mintSoft: const Color(0xFF3A1626),
              ink: const Color(0xFFF8EAEF),
              muted: const Color(0xFFB89AA7),
              line: const Color(0xFF3A2430),
              heroStart: const Color(0xFF4E1730),
              heroMid: const Color(0xFF3A0F23),
              heroEnd: const Color(0xFF220813),
              prayerBg: const Color(0xFF281119),
            )
          : base.copyWith(
              canvas: const Color(0xFFFBF1F4),
              surfaceAlt: const Color(0xFFF8E6EC),
              emerald: const Color(0xFFB4375E),
              emeraldDeep: const Color(0xFF5A1530),
              emeraldGlow: const Color(0xFFD9577F),
              mintSoft: const Color(0xFFFBE3EA),
              ink: const Color(0xFF26101A),
              muted: const Color(0xFF7D5F6B),
              line: const Color(0xFFF0DDE4),
              heroStart: const Color(0xFF5A1530),
              heroMid: const Color(0xFFB4375E),
              heroEnd: const Color(0xFFD9577F),
              prayerBg: const Color(0xFF65183A),
            );
    default:
      return base;
  }
}
