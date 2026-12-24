import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Bespoke organic acoustic-contour painter used for non-boxy studio headers
/// and mood-tinted backdrops.
class StudioMoodWavePainter extends CustomPainter {
  const StudioMoodWavePainter({required this.accent, this.seed = 0});

  final Color accent;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.75, -0.4),
        radius: 1.15,
        colors: [accent.withValues(alpha: 0.18), accent.withValues(alpha: 0.0)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glowPaint);

    final phase = (seed % 17) * 0.35;
    for (var layer = 0; layer < 3; layer++) {
      final path = Path();
      final baseY = size.height * (0.48 + layer * 0.16);
      final amplitude = 7.0 + layer * 4.5;
      final freq = 2.1 + layer * 0.65;
      path.moveTo(0, baseY);
      const steps = 36;
      for (var i = 1; i <= steps; i++) {
        final t = i / steps;
        final x = size.width * t;
        final y =
            baseY +
            math.sin(t * math.pi * freq + phase + layer * 0.9) * amplitude;
        path.lineTo(x, y);
      }
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25 - layer * 0.2
        ..color = accent.withValues(alpha: 0.24 - layer * 0.06);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant StudioMoodWavePainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.seed != seed;
}
