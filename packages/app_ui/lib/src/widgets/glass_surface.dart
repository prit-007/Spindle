import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Frosted smoked-glass surface with [BackdropFilter] blur, diagonal frost
/// sheen, and a subtle top-edge specular highlight border.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.blurSigma = 18.0,
    this.opacity = 0.52,
    this.accentBorderColor,
    this.padding,
    this.liteMode = false,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blurSigma;
  final double opacity;
  final Color? accentBorderColor;
  final EdgeInsetsGeometry? padding;
  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final disableBlur = liteMode || MediaQuery.disableAnimationsOf(context);
    final effectiveOpacity = disableBlur
        ? (opacity + 0.28).clamp(0.0, 0.92)
        : opacity.clamp(0.0, 0.88);
    final borderColor = accentBorderColor != null
        ? accentBorderColor!.withValues(alpha: 0.34)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.16);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.secondary.withValues(
              alpha: (effectiveOpacity + 0.08).clamp(0.0, 0.92),
            ),
            colors.secondary.withValues(alpha: effectiveOpacity),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.background.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (disableBlur || blurSigma <= 0) {
      return RepaintBoundary(
        child: ClipRRect(borderRadius: borderRadius, child: inner),
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: inner,
        ),
      ),
    );
  }
}
