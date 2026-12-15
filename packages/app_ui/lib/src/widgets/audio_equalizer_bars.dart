import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Compact 4-bar 60fps animated equalizer indicator for active playback.
class AudioEqualizerBars extends StatefulWidget {
  const AudioEqualizerBars({
    required this.isPlaying,
    required this.color,
    this.size = 18,
    super.key,
  });

  final bool isPlaying;
  final Color color;
  final double size;

  @override
  State<AudioEqualizerBars> createState() => _AudioEqualizerBarsState();
}

class _AudioEqualizerBarsState extends State<AudioEqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(AudioEqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _EqBarsPainter(
              phase: (widget.isPlaying && !disableAnimations)
                  ? _controller.value * 2 * math.pi
                  : 0.0,
              isPlaying: widget.isPlaying && !disableAnimations,
              color: widget.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _EqBarsPainter extends CustomPainter {
  const _EqBarsPainter({
    required this.phase,
    required this.isPlaying,
    required this.color,
  });

  final double phase;
  final bool isPlaying;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 4;
    final gap = size.width * 0.12;
    final barWidth = (size.width - gap * (barCount - 1)) / barCount;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    const offsets = [0.0, 1.4, 2.7, 0.8];
    const speeds = [1.0, 1.5, 1.2, 1.7];

    for (var i = 0; i < barCount; i++) {
      final level = isPlaying
          ? 0.28 + 0.72 * (0.5 + 0.5 * math.sin(phase * speeds[i] + offsets[i]))
          : 0.25 + (i % 2) * 0.15;
      final h = math.max(2.0, size.height * level);
      final left = i * (barWidth + gap);
      final top = size.height - h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barWidth, h),
          Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EqBarsPainter oldDelegate) =>
      phase != oldDelegate.phase ||
      isPlaying != oldDelegate.isPlaying ||
      color != oldDelegate.color;
}
