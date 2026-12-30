import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Material 3 Expressive-inspired morphing polar-curve indicator for lyrics
/// loading states and instrumental intro/interlude/outro gaps.
///
/// Interpolates lobe count and harmonic wave amplitude smoothly across:
/// - Soft circle (`amplitude: 0.0`)
/// - Rounded squircle (`4 lobes, amplitude: 0.09`)
/// - Scalloped cookie (`8 lobes, amplitude: 0.11`)
/// - Expressive flower (`10 lobes, amplitude: 0.15`)
/// while rotating slowly (`1 rev / 6s`) inside a [RepaintBoundary].
class MorphingSquircleIndicator extends StatefulWidget {
  const MorphingSquircleIndicator({
    this.size = 30.0,
    this.color,
    this.isCountdown = false,
    this.isPlaying = true,
    this.progress,
    this.progressListenable,
    super.key,
  });

  final double size;
  final Color? color;

  /// When true (e.g. final 1.5s before vocals enter), scales down slightly
  /// to signal the upcoming vocal entrance.
  final bool isCountdown;

  /// Gates the morphing rotation animation when playback is paused.
  final bool isPlaying;

  /// Optional normalized progress (`0.0..1.0`) for instrumental gap countdowns,
  /// rendered as a crisp circular progress ring around the morphing squircle.
  final double? progress;

  /// Draw-phase progress listenable (`0.0..1.0`) that repaints the progress ring
  /// without rebuilding parent widgets.
  final ValueListenable<double>? progressListenable;

  @override
  State<MorphingSquircleIndicator> createState() =>
      _MorphingSquircleIndicatorState();
}

class _MorphingSquircleIndicatorState extends State<MorphingSquircleIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MorphingSquircleIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldAnimate = widget.isPlaying && !disableAnimations;
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        unawaited(_controller.repeat());
      }
    } else if (_controller.isAnimating) {
      _controller.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final tint = widget.color ?? colors.primary;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final hasProgress =
        widget.progressListenable != null || widget.progress != null;

    return RepaintBoundary(
      child: AnimatedScale(
        scale: widget.isCountdown ? 0.72 : 1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(widget.size),
                painter: _MorphingPolarPainter(
                  animation: (disableAnimations || !widget.isPlaying)
                      ? null
                      : _controller,
                  color: tint,
                ),
              ),
              if (hasProgress)
                Positioned.fill(
                  child: CustomPaint(
                    key: const Key('morphing_squircle_progress_ring'),
                    painter: _SquircleProgressRingPainter(
                      progress: widget.progress,
                      progressListenable: widget.progressListenable,
                      color: tint,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MorphingPolarPainter extends CustomPainter {
  _MorphingPolarPainter({required this.animation, required this.color})
    : super(repaint: animation);

  final Animation<double>? animation;
  final Color color;

  static const _shapes = <({double lobes, double amp})>[
    (lobes: 4.0, amp: 0.0), // Soft circle
    (lobes: 4.0, amp: 0.09), // Rounded squircle
    (lobes: 8.0, amp: 0.11), // Scalloped cookie
    (lobes: 10.0, amp: 0.15), // Expressive flower
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation?.value ?? 0.25;
    final morphPos = (t * _shapes.length) % _shapes.length;
    final i0 = morphPos.floor();
    final i1 = (i0 + 1) % _shapes.length;
    final frac = morphPos - i0;

    final s0 = _shapes[i0];
    final s1 = _shapes[i1];
    final lobes = s0.lobes + (s1.lobes - s0.lobes) * frac;
    final amp = s0.amp + (s1.amp - s0.amp) * frac;

    final center = Offset(size.width / 2, size.height / 2);
    final baseR = (math.min(size.width, size.height) / 2) * 0.80;
    final rot = t * 2 * math.pi;

    const steps = 72;
    final path = Path();
    for (var k = 0; k <= steps; k++) {
      final theta = (k / steps) * 2 * math.pi;
      final r = baseR * (1.0 + amp * math.cos(lobes * theta));
      final a = theta + rot;
      final x = center.dx + r * math.cos(a);
      final y = center.dy + r * math.sin(a);
      if (k == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _MorphingPolarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.animation != animation;
}

class _SquircleProgressRingPainter extends CustomPainter {
  _SquircleProgressRingPainter({
    required this.color,
    this.progress,
    this.progressListenable,
  }) : super(repaint: progressListenable);

  final double? progress;
  final ValueListenable<double>? progressListenable;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 1.25;
    if (radius <= 0) return;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final currentProgress = (progressListenable?.value ?? progress ?? 0.0)
        .clamp(0.0, 1.0);
    final sweep = 2 * math.pi * currentProgress;
    if (sweep <= 0.001) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SquircleProgressRingPainter oldDelegate) =>
      oldDelegate.progressListenable != progressListenable ||
      ((oldDelegate.progress ?? 0.0) - (progress ?? 0.0)).abs() >= 0.004 ||
      oldDelegate.color != color;
}
