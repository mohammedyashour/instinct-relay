import 'package:flutter/widgets.dart';

/// Design reference width. All mockups are 804 x 1429 px.
const double kDesignWidth = 804;

/// Converts design pixels (measured on the 804 px mockups) to logical pixels
/// for the current screen width. Clamped so tablets and tiny phones stay sane.
extension RelayScaleX on BuildContext {
  double get relayScale {
    final w = MediaQuery.sizeOf(this).width;
    return (w / kDesignWidth).clamp(0.38, 1.1).toDouble();
  }

  /// Design px -> logical px.
  double s(double designPx) => designPx * relayScale;
}

/// Shared design-token colors taken from the mockups.
abstract final class RelayDesign {
  static const skyTop = Color(0xFFBFE4F8);
  static const skyMid = Color(0xFFDFF3FF);
  static const skyBottom = Color(0xFFF2FAFF);
  static const green = Color(0xFF0E7C59);
  static const greenDark = Color(0xFF0A5C43);
  static const titleInk = Color(0xFF0B4A38);
  static const bodyInk = Color(0xFF5C6B7A);
  static const amberText = Color(0xFFB7791F);
  static const cardShadow = Color(0x1A1E5AA8);
  static const goldTop = Color(0xFFFFD54F);
  static const goldBottom = Color(0xFFFFB02E);
}
