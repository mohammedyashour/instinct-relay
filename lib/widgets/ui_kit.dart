import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_style.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';

/// Tactile pressable wrapper giving a subtle 0.97 scale response on press.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool haptic;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null && widget.onLongPress == null
          ? null
          : (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.97 : 1.0,
        duration: RelayMotion.press,
        curve: RelayMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Consistent elevated flat card with subtle border and optional tap feedback.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = RelayStyle.radiusCard,
    this.color,
    this.borderColor,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final styleOpacity =
        AppStyles.surfaceOpacity(context.appStyleId, p.isDark);
    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color:
            (color ?? p.surface).withValues(alpha: styleOpacity * (color ?? p.surface).a),
        borderRadius: BorderRadius.circular(radius),
        border: borderColor != null
            ? Border.all(color: borderColor!)
            : (p.isDark ? Border.all(color: p.line) : null),
        boxShadow: p.isDark ? null : RelayStyle.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (onTap == null && onLongPress == null) return box;
    return PressableScale(haptic: false, child: box);
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.leading,
    this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 16),
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? leading;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: p.muted, height: 1.3),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    decoration: BoxDecoration(
                      color: p.emeraldGlow,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: TextStyle(fontSize: 12, color: p.muted)),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.background,
    this.icon,
    this.dot = false,
  });

  final String label;
  final Color color;
  final Color? background;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: p.mintSoft,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.emerald.withValues(alpha: 0.15)),
              ),
              child: Icon(icon, color: p.emerald, size: 30),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, height: 1.5, fontSize: 13.5),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}


/// Shared shape and shadow tokens for the card style.
abstract final class RelayStyle {
  static const double radiusCard = RelayRadius.card;
  static const double radiusTile = RelayRadius.tile;
  static const double radiusPill = RelayRadius.pill;

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: const Color(0xFF0A241B).withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: const Color(0xFF0A241B).withValues(alpha: 0.04),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];
}

/// Screen background: a light mint gradient (plain canvas in dark mode).
class RelayBackdrop extends StatelessWidget {
  const RelayBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final styleId = context.appStyleId;
    final bg = AppStyles.background(styleId, p.isDark);
    final base = DecoratedBox(
      decoration: bg != null
          ? const BoxDecoration()
          : BoxDecoration(
              color: p.canvas,
              gradient: p.isDark
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // Final design: light sky gradient behind every screen.
                      colors: [
                        RelayDesign.skyTop,
                        RelayDesign.skyMid,
                        RelayDesign.skyBottom,
                      ],
                    ),
            ),
      child: child,
    );
    if (bg == null) return base;
    // Glass/snow styles: scenic backdrop art with a texture overlay and, for
    // snow, frosted corner accents. Cards above stay translucent so the art
    // reads through.
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(bg, fit: BoxFit.cover),
        if (styleId == 'snow')
          IgnorePointer(
            child: Opacity(
              opacity: p.isDark ? 0.18 : 0.28,
              child:
                  Image.asset(AppStyles.snowFrost, repeat: ImageRepeat.repeat),
            ),
          ),
        if (styleId == 'glass')
          IgnorePointer(
            child: Opacity(
              opacity: p.isDark ? 0.15 : 0.25,
              child: Image.asset(AppStyles.glassGlint,
                  repeat: ImageRepeat.repeat),
            ),
          ),
        if (styleId == 'snow') ...[
          PositionedDirectional(
            top: context.s(8),
            start: context.s(12),
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.9,
                child: Image.asset(AppStyles.snowAccents[0],
                    width: context.s(44), height: context.s(44)),
              ),
            ),
          ),
          PositionedDirectional(
            top: context.s(40),
            end: context.s(16),
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.8,
                child: Image.asset(AppStyles.snowAccents[1],
                    width: context.s(36), height: context.s(36)),
              ),
            ),
          ),
        ],
        base,
      ],
    );
  }
}

/// Small rounded green action button with an optional arrow ("عرض", "ابدأ").
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.arrow_back_rounded,
    this.light = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  /// True on a dark green surface (white-tinted pill).
  final bool light;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = light ? const Color(0xFF199573) : p.emerald;
    final fg = p.isDark && !light ? const Color(0xFF06251C) : Colors.white;
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(RelayStyle.radiusPill),
          border: light
              ? Border.all(color: Colors.white.withValues(alpha: 0.22))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
            if (icon != null) ...[
              const SizedBox(width: 6),
              Icon(icon, size: 15, color: fg),
            ],
          ],
        ),
      ),
    );
  }
}


/// Round white back button with a soft shadow (page headers).
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'رجوع',
      child: PressableScale(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: p.surface,
            shape: BoxShape.circle,
            border: p.isDark ? Border.all(color: p.line) : null,
            boxShadow: p.isDark ? null : RelayStyle.softShadow,
          ),
          child: Icon(Icons.arrow_forward_rounded, color: p.ink, size: 20),
        ),
      ),
    );
  }
}
