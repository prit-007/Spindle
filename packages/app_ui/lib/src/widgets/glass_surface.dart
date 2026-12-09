import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Translucent smoked-glass surface with an optional [BackdropFilter] blur and
/// a subtle top-edge specular highlight border.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.blurSigma = 18.0,
    this.opacity = 0.68,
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
    final topBorder = accentBorderColor != null
        ? accentBorderColor!.withValues(alpha: 0.28)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.14);
    final bottomBorder = accentBorderColor != null
        ? accentBorderColor!.withValues(alpha: 0.08)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.03);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: opacity),
        borderRadius: borderRadius,
        border: Border.all(color: topBorder, width: 1),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.secondary.withValues(alpha: (opacity + 0.08).clamp(0.0, 1.0)),
            colors.secondary.withValues(alpha: opacity),
            bottomBorder,
          ],
          stops: const [0.0, 0.7, 1.0],
        ),
      ),
      child: child,
    );

    if (disableBlur || blurSigma <= 0) {
      return ClipRRect(borderRadius: borderRadius, child: inner);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: inner,
      ),
    );
  }
}
