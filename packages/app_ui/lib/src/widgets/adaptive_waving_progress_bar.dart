import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Device-adaptive, playful waving progress indicator that renders
/// horizontally on landscape/desktop surfaces and vertically on portrait
/// surfaces (or along the explicitly requested [axis]).
class AdaptiveWavingProgressBar extends StatefulWidget {
  const AdaptiveWavingProgressBar({
    required this.progress,
    required this.isPlaying,
    required this.accentColor,
    this.isBuffering = false,
    this.axis,
    this.trackColor,
    this.onSeekFraction,
    super.key,
  });

  final double progress;
  final bool isPlaying;
  final bool isBuffering;
  final Color accentColor;
  final Axis? axis;
  final Color? trackColor;
  final ValueChanged<double>? onSeekFraction;

  @override
  State<AdaptiveWavingProgressBar> createState() =>
      _AdaptiveWavingProgressBarState();
}

class _AdaptiveWavingProgressBarState extends State<AdaptiveWavingProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phaseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AdaptiveWavingProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.isBuffering != widget.isBuffering) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disabled = MediaQuery.disableAnimationsOf(context);
    final active = widget.isPlaying && !widget.isBuffering && !disabled;
    if (active) {
      if (!_phaseController.isAnimating) {
        _phaseController.repeat();
      }
    } else {
      if (_phaseController.isAnimating) {
        _phaseController.stop();
      }
    }
  }

  @override
  void dispose() {
    _phaseController.dispose();
    super.dispose();
  }

  void _handleSeek(Offset localPosition, Size size, Axis axis) {
    final onSeek = widget.onSeekFraction;
    if (onSeek == null) return;
    final fraction = axis == Axis.horizontal
        ? (size.width <= 0 ? 0.0 : localPosition.dx / size.width)
        : (size.height <= 0 ? 0.0 : 1.0 - (localPosition.dy / size.height));
    onSeek(fraction.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final isPortrait =
        screen.height > screen.width && screen.shortestSide < 600;
    final effectiveAxis =
        widget.axis ?? (isPortrait ? Axis.vertical : Axis.horizontal);
    final trackColor = widget.trackColor ?? context.theme.colors.border;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 160,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 28,
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onSeekFraction == null
              ? null
              : (d) => _handleSeek(d.localPosition, size, effectiveAxis),
          onHorizontalDragUpdate:
              widget.onSeekFraction != null && effectiveAxis == Axis.horizontal
              ? (d) => _handleSeek(d.localPosition, size, effectiveAxis)
              : null,
          onVerticalDragUpdate:
              widget.onSeekFraction != null && effectiveAxis == Axis.vertical
              ? (d) => _handleSeek(d.localPosition, size, effectiveAxis)
              : null,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _phaseController,
              builder: (context, _) => CustomPaint(
                size: size,
                painter: _AdaptiveWavingPainter(
                  axis: effectiveAxis,
                  progress: widget.progress.clamp(0.0, 1.0),
                  phase: _phaseController.value * math.pi * 2,
                  isPlaying: widget.isPlaying && !widget.isBuffering,
                  accentColor: widget.accentColor,
                  trackColor: trackColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AdaptiveWavingPainter extends CustomPainter {
  const _AdaptiveWavingPainter({
    required this.axis,
    required this.progress,
    required this.phase,
    required this.isPlaying,
    required this.accentColor,
    required this.trackColor,
  });

  final Axis axis;
  final double progress;
  final double phase;
  final bool isPlaying;
  final Color accentColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final wavePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()..color = accentColor;

    final amp = isPlaying ? 4.2 : 0.0;
    const steps = 64;

    if (axis == Axis.horizontal) {
      final midY = size.height / 2;
      final splitX = size.width * progress;
      canvas.drawLine(
        Offset(splitX, midY),
        Offset(size.width, midY),
        trackPaint,
      );

      final path = Path();
      final activeSteps = math.max(1, (steps * progress).round());
      for (var i = 0; i <= activeSteps; i++) {
        final t = i / activeSteps;
        final x = splitX * t;
        final y =
            midY +
            math.sin((x / math.max(24.0, size.width)) * math.pi * 8 + phase) *
                amp;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, wavePaint);
      final endY =
          midY +
          math.sin(
                (splitX / math.max(24.0, size.width)) * math.pi * 8 + phase,
              ) *
              amp;
      canvas.drawCircle(Offset(splitX, endY), 4.8, dotPaint);
    } else {
      final midX = size.width / 2;
      final splitY = size.height * (1.0 - progress);
      canvas.drawLine(Offset(midX, 0), Offset(midX, splitY), trackPaint);

      final path = Path();
      final activeSteps = math.max(1, (steps * progress).round());
      for (var i = 0; i <= activeSteps; i++) {
        final t = i / activeSteps;
        final y = size.height - (size.height - splitY) * t;
        final x =
            midX +
            math.sin(
                  ((size.height - y) / math.max(24.0, size.height)) *
                          math.pi *
                          8 +
                      phase,
                ) *
                amp;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, wavePaint);
      final endX =
          midX +
          math.sin(
                ((size.height - splitY) / math.max(24.0, size.height)) *
                        math.pi *
                        8 +
                    phase,
              ) *
              amp;
      canvas.drawCircle(Offset(endX, splitY), 4.8, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AdaptiveWavingPainter oldDelegate) =>
      oldDelegate.axis != axis ||
      (oldDelegate.progress - progress).abs() * 200.0 >= 0.5 ||
      oldDelegate.phase != phase ||
      oldDelegate.isPlaying != isPlaying ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.trackColor != trackColor;
}
