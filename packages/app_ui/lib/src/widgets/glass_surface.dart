import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Solid, calm surface used across the app shell.
///
/// Previously a frosted blurred surface; now intentionally solid to avoid
/// `BackdropFilter`/overdraw cost and to keep a mature, high-contrast look.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.blurSigma = 0.0,
    this.opacity = 1.0,
    this.accentBorderColor,
    this.padding,
    this.liteMode = false,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;
  // Kept for API compatibility with existing call sites; ignored.
  final double blurSigma;
  final double opacity;
  final Color? accentBorderColor;
  final EdgeInsetsGeometry? padding;
  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final borderColor = accentBorderColor != null
        ? accentBorderColor!.withValues(alpha: 0.45)
        : const Color(0xFF242832);
    final fill =
        Color.lerp(colors.secondary, colors.muted, 0.35) ?? colors.secondary;

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: borderRadius,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}
