import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Custom-painted concentric geometric vinyl/wave artwork for auto-generated
/// Sonic Mix cards on the Home dashboard.
class GenerativeMixCoverPainter extends CustomPainter {
  const GenerativeMixCoverPainter({required this.accent, required this.seed});

  final Color accent;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final hsl = HSLColor.fromColor(accent);
    final secondary = hsl
        .withHue((hsl.hue + 48) % 360)
        .withLightness(0.32)
        .toColor();
    final bgRect = Offset.zero & size;

    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            hsl.withLightness(0.22).toColor(),
            const Color(0xFF0E1016),
            secondary.withValues(alpha: 0.6),
          ],
        ).createShader(bgRect),
    );

    final center = Offset(
      size.width * (0.65 + ((seed % 5) - 2) * 0.05),
      size.height * (0.45 + ((seed % 3) - 1) * 0.06),
    );
    final maxR = math.max(size.width, size.height) * 0.72;
    for (var i = 1; i <= 4; i++) {
      final r = maxR * (i / 4);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = accent.withValues(alpha: 0.28 - i * 0.04),
      );
    }

    canvas.drawCircle(
      center,
      maxR * 0.16,
      Paint()..color = accent.withValues(alpha: 0.72),
    );
  }

  @override
  bool shouldRepaint(GenerativeMixCoverPainter oldDelegate) =>
      accent != oldDelegate.accent || seed != oldDelegate.seed;
}
