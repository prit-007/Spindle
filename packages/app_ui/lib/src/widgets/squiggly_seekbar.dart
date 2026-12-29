import 'dart:math' as math;

import 'package:app_ui/src/playback_seek_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Expressive squiggly/wavy seekbar ported from Metrolist's `SquigglyProgress`
/// & `PlaybackProgressSlider`.
///
/// Repaints purely inside a [CustomPainter] driven by [progressListenable],
/// [seekPreview], and internal phase/amplitude controllers — zero widget
/// rebuilds during playback or scrubbing, and zero snap-back on release.
class SquigglySeekbar extends StatefulWidget {
  const SquigglySeekbar({
    required this.progressListenable,
    required this.duration,
    required this.color,
    required this.isPlaying,
    this.isBuffering = false,
    this.bufferedListenable,
    this.seekPreview,
    this.onSeek,
    this.thickness = 3.2,
    this.showThumb = true,
    super.key,
  });

  final ValueListenable<double> progressListenable;
  final ValueListenable<double>? bufferedListenable;
  final Duration duration;
  final Color color;
  final bool isPlaying;
  final bool isBuffering;
  final PlaybackSeekPreview? seekPreview;
  final ValueChanged<Duration>? onSeek;
  final double thickness;
  final bool showThumb;

  @override
  State<SquigglySeekbar> createState() => _SquigglySeekbarState();
}

class _SquigglySeekbarState extends State<SquigglySeekbar>
    with TickerProviderStateMixin {
  late final AnimationController _phaseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );
  late final AnimationController _amplitudeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: (widget.isPlaying && !widget.isBuffering) ? 1.0 : 0.0,
  );
  bool _isDragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant SquigglySeekbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.isBuffering != widget.isBuffering) {
      _syncAnimations();
    }
  }

  void _syncAnimations() {
    final disabled = MediaQuery.disableAnimationsOf(context);
    final active =
        widget.isPlaying && !widget.isBuffering && !_isDragging && !disabled;
    if (active) {
      if (!_phaseController.isAnimating) {
        _phaseController.repeat();
      }
      _amplitudeController.animateTo(
        1.0,
        curve: const Cubic(0.05, 0.7, 0.1, 1.0),
      );
    } else {
      if (_phaseController.isAnimating) {
        _phaseController.stop();
      }
      _amplitudeController.animateTo(
        0.0,
        duration: disabled ? Duration.zero : const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Duration _durationForFraction(double fraction) {
    final ms = widget.duration.inMilliseconds;
    if (ms <= 0) return Duration.zero;
    return Duration(milliseconds: (ms * fraction.clamp(0.0, 1.0)).round());
  }

  double _fractionForLocalX(double dx, double width) {
    if (width <= 0) return 0.0;
    return (dx / width).clamp(0.0, 1.0);
  }

  void _beginDrag(double dx, double width) {
    final f = _fractionForLocalX(dx, width);
    _isDragging = true;
    _syncAnimations();
    widget.seekPreview?.begin(_durationForFraction(f));
  }

  void _updateDrag(double dx, double width) {
    final f = _fractionForLocalX(dx, width);
    widget.seekPreview?.update(_durationForFraction(f));
  }

  void _endDrag(double dx, double width) {
    final f = _fractionForLocalX(dx, width);
    final target = _durationForFraction(f);
    _isDragging = false;
    _syncAnimations();
    HapticFeedback.lightImpact();
    widget.seekPreview?.hold(target);
    widget.onSeek?.call(target);
  }

  @override
  void dispose() {
    _phaseController.dispose();
    _amplitudeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 280.0;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onSeek == null
              ? null
              : (d) => _endDrag(d.localPosition.dx, width),
          onHorizontalDragStart: widget.onSeek == null
              ? null
              : (d) => _beginDrag(d.localPosition.dx, width),
          onHorizontalDragUpdate: widget.onSeek == null
              ? null
              : (d) => _updateDrag(d.localPosition.dx, width),
          onHorizontalDragEnd: widget.onSeek == null
              ? null
              : (_) {
                  final held = widget.seekPreview?.value;
                  _isDragging = false;
                  _syncAnimations();
                  if (held != null) {
                    widget.seekPreview?.hold(held);
                    widget.onSeek?.call(held);
                  }
                },
          onHorizontalDragCancel: () {
            _isDragging = false;
            _syncAnimations();
            widget.seekPreview?.cancel();
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(width, 40),
              painter: _SquigglySeekbarPainter(
                progressListenable: widget.progressListenable,
                bufferedListenable: widget.bufferedListenable,
                seekPreview: widget.seekPreview,
                duration: widget.duration,
                phaseAnimation: _phaseController,
                amplitudeAnimation: _amplitudeController,
                color: widget.color,
                thickness: widget.thickness,
                showThumb: widget.showThumb,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SquigglySeekbarPainter extends CustomPainter {
  _SquigglySeekbarPainter({
    required this.progressListenable,
    required this.bufferedListenable,
    required this.seekPreview,
    required this.duration,
    required this.phaseAnimation,
    required this.amplitudeAnimation,
    required this.color,
    required this.thickness,
    required this.showThumb,
  }) : super(
         repaint: Listenable.merge([
           progressListenable,
           ?bufferedListenable,
           ?seekPreview,
           phaseAnimation,
           amplitudeAnimation,
         ]),
       );

  final ValueListenable<double> progressListenable;
  final ValueListenable<double>? bufferedListenable;
  final PlaybackSeekPreview? seekPreview;
  final Duration duration;
  final Animation<double> phaseAnimation;
  final Animation<double> amplitudeAnimation;
  final Color color;
  final double thickness;
  final bool showThumb;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final previewPos = seekPreview?.value;
    final totalMs = duration.inMilliseconds;
    final played = (previewPos != null && totalMs > 0)
        ? (previewPos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : progressListenable.value.clamp(0.0, 1.0);
    final buffered = (bufferedListenable?.value ?? played).clamp(played, 1.0);

    final inset = math.min(thickness / 2.0, size.width / 2.0);
    final trackWidth = math.max(0.0, size.width - inset * 2.0);
    final playedX = inset + trackWidth * played;
    final bufferedX = inset + trackWidth * buffered;
    final centerY = size.height / 2.0;

    final inactivePaint = Paint()
      ..color = color.withValues(alpha: color.a * 0.28)
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final bufferedPaint = Paint()
      ..color = color.withValues(alpha: color.a * 0.45)
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final activePaint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Inactive track
    if (bufferedX < size.width - inset) {
      canvas.drawLine(
        Offset(bufferedX, centerY),
        Offset(size.width - inset, centerY),
        inactivePaint,
      );
    }

    // Buffered segment
    if (bufferedX > playedX) {
      canvas.drawLine(
        Offset(playedX, centerY),
        Offset(bufferedX, centerY),
        bufferedPaint,
      );
    }

    // Active wave or flat segment
    final maxAmp = math.min(
      thickness * 0.75,
      math.max(0.0, (size.height - thickness) / 2.0),
    );
    final amp = maxAmp * amplitudeAnimation.value.clamp(0.0, 1.0);

    if (amp <= 0.1 || playedX <= inset + 1.0) {
      if (playedX > inset) {
        canvas.drawLine(
          Offset(inset, centerY),
          Offset(playedX, centerY),
          activePaint,
        );
      }
    } else {
      final wavelength = math.max(12.0, thickness * 10.0);
      final phaseOffset = phaseAnimation.value * wavelength;
      final path = Path();
      var x = inset - (phaseOffset % wavelength);
      var sign = 1.0;
      var currentAmp = 0.0;
      path.moveTo(x, centerY);
      while (x < playedX + wavelength) {
        sign = -sign;
        final nextX = x + wavelength / 2.0;
        final midX = x + wavelength / 4.0;
        final nextAmp = sign * amp;
        path.cubicTo(
          midX,
          centerY + currentAmp,
          midX,
          centerY + nextAmp,
          nextX,
          centerY + nextAmp,
        );
        currentAmp = nextAmp;
        x = nextX;
      }
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(inset, 0, playedX, size.height));
      canvas.drawPath(path, activePaint);
      canvas.restore();
    }

    if (showThumb) {
      final thumbW = math.max(4.0, thickness);
      final thumbH = math.max(16.0, 2.0 * (maxAmp + thickness));
      final thumbRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(playedX, centerY),
          width: thumbW,
          height: thumbH,
        ),
        Radius.circular(thumbW / 2.0),
      );
      canvas.drawRRect(thumbRect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _SquigglySeekbarPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.thickness != thickness ||
      oldDelegate.showThumb != showThumb ||
      oldDelegate.duration != duration;
}
