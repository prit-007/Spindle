import 'dart:ui' as ui show lerpDouble;

import 'package:app_ui/src/theme/studio_motion.dart';
import 'package:flutter/widgets.dart';

/// Single-surface bounds-morphing container that expands a collapsed bar's
/// exact [Rect] into a full-screen player sheet with split-phase crossfading
/// and interactive vertical drag-to-collapse.
///
/// Lays out [expandedChild] once at full viewport size inside a
/// [RepaintBoundary] and drives the entire open/close spring via GPU-composited
/// `Transform` + `ClipRRect` + `Opacity` (zero per-frame relayout or custom
/// `ClipPath` rasterization).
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

        final cachedExpanded = RepaintBoundary(
          child: SizedBox.fromSize(
            size: fullSize,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragUpdate: onVerticalDragUpdate,
              onVerticalDragEnd: onVerticalDragEnd,
              child: expandedChild,
            ),
          ),
        );

        return AnimatedBuilder(
          animation: progress,
          child: cachedExpanded,
          builder: (context, prebuiltExpanded) {
            final t = progress.value.clamp(0.0, 1.0);
            if (t <= 0.001) {
              return const SizedBox.shrink();
            }
            final rect = Rect.lerp(effectiveCollapsed, fullRect, t) ?? fullRect;
            final radius = ui.lerpDouble(collapsedRadius, 0.0, t) ?? 0.0;
            final collapsedOpacity = StudioMotion.splitCollapsedOpacity(t);
            final expandedOpacity = StudioMotion.splitExpandedOpacity(t);
            final scaleX = fullSize.width > 0
                ? (rect.width / fullSize.width).clamp(0.01, 1.0)
                : 1.0;
            final scaleY = fullSize.height > 0
                ? (rect.height / fullSize.height).clamp(0.01, 1.0)
                : 1.0;

            Widget surface = ColoredBox(
              color: surfaceColor,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(
                    offstage: expandedOpacity <= 0.0,
                    child: Opacity(
                      opacity: expandedOpacity,
                      child: prebuiltExpanded,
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
            );

            final clipActive = radius > 0.5;
            final clippedSurface = ClipRRect(
              borderRadius: clipActive
                  ? BorderRadius.circular(radius)
                  : BorderRadius.zero,
              clipBehavior: clipActive ? Clip.antiAlias : Clip.none,
              child: surface,
            );

            return Transform.translate(
              offset: rect.topLeft,
              child: Transform.scale(
                alignment: Alignment.topLeft,
                scaleX: scaleX,
                scaleY: scaleY,
                child: SizedBox.fromSize(size: fullSize, child: clippedSurface),
              ),
            );
          },
        );
      },
    );
  }
}
