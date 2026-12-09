import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// CustomPainter drawing a smooth cubic Bezier activity sparkline with
/// a vertical gradient fill and glowing endpoint dot for 7-day listening activity.
class ListeningSparklinePainter extends CustomPainter {
  const ListeningSparklinePainter({
    required this.values,
    required this.accentColor,
    this.strokeWidth = 2.4,
  });

  /// Activity values (e.g. minutes per day over the last 7 days).
  final List<double> values;

  /// Primary accent color for the line, gradient fill, and endpoint glow.
  final Color accentColor;

  /// Width of the Bezier curve stroke.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final pointsData = values.isEmpty
        ? const <double>[0.2, 0.35, 0.25, 0.6, 0.45, 0.8, 0.7]
        : values;

    final maxVal = pointsData.reduce(math.max);
    final minVal = pointsData.reduce(math.min);
    final span = (maxVal - minVal).abs() < 1e-6 ? 1.0 : (maxVal - minVal);

    const topPad = 6.0;
    const bottomPad = 6.0;
    final usableHeight = math.max(4.0, size.height - topPad - bottomPad);

    final offsets = <Offset>[];
    if (pointsData.length == 1) {
      final y = topPad + usableHeight * 0.5;
      offsets.add(Offset(0, y));
      offsets.add(Offset(size.width, y));
    } else {
      final stepX = size.width / (pointsData.length - 1);
      for (var i = 0; i < pointsData.length; i++) {
        final norm = (pointsData[i] - minVal) / span;
        final x = i * stepX;
        final y = topPad + usableHeight * (1.0 - norm);
        offsets.add(Offset(x, y));
      }
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final controlX = (p0.dx + p1.dx) * 0.5;
      linePath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    // Subtle baseline grid lines
    final gridPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - bottomPad),
      Offset(size.width, size.height - bottomPad),
      gridPaint,
    );

    // Gradient fill beneath the curve
    final fillPath = Path.from(linePath)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: 0.34),
          accentColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    // Smooth curve stroke
    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    // Glowing endpoint dot
    final end = offsets.last;
    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawCircle(end, 6.5, glowPaint);

    final dotPaint = Paint()..color = accentColor;
    canvas.drawCircle(end, 3.6, dotPaint);

    final centerDotPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(end, 1.5, centerDotPaint);
  }

  @override
  bool shouldRepaint(covariant ListeningSparklinePainter oldDelegate) {
    if (oldDelegate.accentColor != accentColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.values.length != values.length) {
      return true;
    }
    for (var i = 0; i < values.length; i++) {
      if (oldDelegate.values[i] != values[i]) return true;
    }
    return false;
  }
}

/// Widget wrapper for [ListeningSparklinePainter] with a [RepaintBoundary].
class ListeningSparkline extends StatelessWidget {
  const ListeningSparkline({
    super.key,
    required this.values,
    required this.accentColor,
    this.height = 56,
  });

  final List<double> values;
  final Color accentColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: ListeningSparklinePainter(
            values: values,
            accentColor: accentColor,
          ),
        ),
      ),
    );
  }
}
