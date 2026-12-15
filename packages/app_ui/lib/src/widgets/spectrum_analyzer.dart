import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Custom-painted 24-band spectrum analyzer driven by [isPlaying] and a
/// deterministic track [seed] envelope.
class _MiniSpectrumPainter extends CustomPainter {
  const _MiniSpectrumPainter({
    required this.color,
    required this.phase,
    required this.seed,
    this.isPlaying = false,
  });

  final Color color;
  final double phase;
  final int seed;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const bands = 24;
    final slotWidth = size.width / bands;
    final barWidth = (slotWidth * 0.58).clamp(2.0, 8.0);
    final t = phase * 2 * math.pi;

    for (var i = 0; i < bands; i++) {
      final freqFactor = 1.0 - (i / bands) * 0.45;
      final harmonic = math.sin(
        t * (1.2 + (i % 5) * 0.35) + (seed % 17) + i * 0.7,
      );
      final amp = isPlaying
          ? (0.28 + 0.62 * (0.5 + 0.5 * harmonic) * freqFactor).clamp(
              0.12,
              0.96,
            )
          : 0.16 + 0.08 * math.sin(i * 0.6 + seed).abs();
      final barHeight = size.height * amp;
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, size.height - barHeight, barWidth, barHeight),
        Radius.circular(barWidth / 2),
      );
      final paint = Paint()
        ..color = color.withValues(alpha: (0.45 + 0.55 * amp).clamp(0.0, 1.0));
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_MiniSpectrumPainter oldDelegate) =>
      color != oldDelegate.color ||
      phase != oldDelegate.phase ||
      seed != oldDelegate.seed ||
      isPlaying != oldDelegate.isPlaying;
}

class SpectrumVisualizer extends StatefulWidget {
  const SpectrumVisualizer({
    required this.color,
    required this.seed,
    this.isPlaying = false,
    super.key,
  });

  final Color color;
  final int seed;
  final bool isPlaying;

  @override
  State<SpectrumVisualizer> createState() => _SpectrumVisualizerState();
}

class _SpectrumVisualizerState extends State<SpectrumVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _sync();
  }

  void _sync() {
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(SpectrumVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _MiniSpectrumPainter(
              color: widget.color,
              phase: disableAnimations ? 0.0 : _controller.value,
              seed: widget.seed,
              isPlaying: widget.isPlaying && !disableAnimations,
            ),
          ),
        ),
      ),
    );
  }
}
