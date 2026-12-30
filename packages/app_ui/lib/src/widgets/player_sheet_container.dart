import 'dart:ui' as ui show lerpDouble;

import 'package:app_ui/src/theme/studio_motion.dart';
import 'package:app_ui/src/widgets/expressive_squircle_shape.dart';
import 'package:flutter/widgets.dart';

/// Single-surface bounds-morphing container that expands a collapsed bar's
/// exact [Rect] into a full-screen player sheet with split-phase crossfading
/// and interactive vertical drag-to-collapse.
class PlayerSheetContainer extends StatelessWidget {
  const PlayerSheetContainer({
    required this.progress,
    required this.collapsedRect,
    required this.expandedChild,
    this.collapsedChild,
    this.collapsedRadius = 14.0,
    this.surfaceColor = const Color(0xFF0A0B0E),
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
    super.key,
  });

  final Animation<double> progress;
  final Rect collapsedRect;
  final double collapsedRadius;
  final Color surfaceColor;
  final Widget? collapsedChild;
  final Widget expandedChild;
  final GestureDragUpdateCallback? onVerticalDragUpdate;
  final GestureDragEndCallback? onVerticalDragEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fullSize = constraints.biggest;
        final fullRect = Offset.zero & fullSize;
        final effectiveCollapsed =
            collapsedRect.isEmpty ||
                collapsedRect.width <= 0 ||
                collapsedRect.height <= 0
            ? Rect.fromLTWH(
                0,
                (fullSize.height - 68).clamp(0.0, fullSize.height),
                fullSize.width,
                68,
              )
            : collapsedRect;

        return AnimatedBuilder(
          animation: progress,
          builder: (context, child) {
            final t = progress.value.clamp(0.0, 1.0);
            if (t <= 0.001) {
              return const SizedBox.shrink();
            }
            final rect = Rect.lerp(effectiveCollapsed, fullRect, t) ?? fullRect;
            final radius = ui.lerpDouble(collapsedRadius, 0.0, t) ?? 0.0;
            final smoothness = 0.6 * (1.0 - (t / 0.2).clamp(0.0, 1.0));
            final collapsedOpacity = StudioMotion.splitCollapsedOpacity(t);
            final expandedOpacity = StudioMotion.splitExpandedOpacity(t);

            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: rect.left,
                  top: rect.top,
                  width: rect.width,
                  height: rect.height,
                  child: ClipPath(
                    clipper: ExpressiveSquircleClipper(
                      radius: radius,
                      smoothness: smoothness,
                    ),
                    child: ColoredBox(
                      color: surfaceColor,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (expandedOpacity > 0.0)
                            Opacity(
                              opacity: expandedOpacity,
                              child: TickerMode(
                                enabled: t > 0.12,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onVerticalDragUpdate: onVerticalDragUpdate,
                                  onVerticalDragEnd: onVerticalDragEnd,
                                  child: child,
                                ),
                              ),
                            ),
                          if (collapsedChild != null && collapsedOpacity > 0.0)
                            IgnorePointer(
                              child: Opacity(
                                opacity: collapsedOpacity,
                                child: collapsedChild,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: expandedChild,
        );
      },
    );
  }
}
