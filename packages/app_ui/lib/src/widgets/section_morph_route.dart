import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Captures the global screen bounds of [context]'s render object.
Rect? captureSourceRect(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  return topLeft & renderObject.size;
}

/// Morphs a source card/container into a full-screen destination page.
///
/// Unlike Hero (which flies one child), this clips and interpolates the whole
/// destination container from [sourceRect] so sections feel like they expand in
/// place and collapse back on pop.
class SectionMorphRoute<T> extends PageRouteBuilder<T> {
  SectionMorphRoute({
    required this.sourceRect,
    required this.destinationBuilder,
    this.sourceRadius = 16.0,
    this.reducedMotion = false,
  }) : super(
          opaque: false,
          barrierDismissible: false,
          maintainState: true,
          transitionDuration: reducedMotion
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 360),
          reverseTransitionDuration: reducedMotion
              ? const Duration(milliseconds: 120)
              : const Duration(milliseconds: 300),
          pageBuilder: (context, animation, secondaryAnimation) =>
              destinationBuilder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final colors = FTheme.of(context).colors;
            final screenSize = MediaQuery.sizeOf(context);
            final fullRect = Offset.zero & screenSize;
            final origin = sourceRect ??
                Rect.fromCenter(
                  center: screenSize.center(Offset.zero),
                  width: screenSize.width * 0.88,
                  height: screenSize.height * 0.25,
                );

            final morphCurve = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInCubic,
            );
            final contentFade = CurvedAnimation(
              parent: animation,
              curve: const Interval(0.22, 0.85, curve: Curves.easeOut),
              reverseCurve: const Interval(0.0, 0.55, curve: Curves.easeIn),
            );

            return AnimatedBuilder(
              animation: morphCurve,
              builder: (context, _) {
                final t = morphCurve.value;
                final currentRect = Rect.lerp(origin, fullRect, t) ?? fullRect;
                final currentRadius = lerpDouble(sourceRadius, 0.0, t) ?? 0.0;
                final scrimAlpha = (0.55 * t).clamp(0.0, 0.55);

                return Stack(
                  children: [
                    IgnorePointer(
                      child: ColoredBox(
                        color: Color.fromRGBO(5, 6, 8, scrimAlpha),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: currentRect,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(currentRadius),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.background,
                            border: t < 0.98
                                ? Border.all(
                                    color: colors.border.withValues(
                                      alpha: (1.0 - t) * 0.8,
                                    ),
                                  )
                                : null,
                          ),
                          child: FadeTransition(
                            opacity: contentFade,
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              minWidth: screenSize.width,
                              maxWidth: screenSize.width,
                              minHeight: screenSize.height,
                              maxHeight: screenSize.height,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );

  final Rect? sourceRect;
  final double sourceRadius;
  final bool reducedMotion;
  final WidgetBuilder destinationBuilder;
}
