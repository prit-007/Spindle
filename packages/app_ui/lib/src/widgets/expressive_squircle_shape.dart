import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Continuous-curvature squircle clipper inspired by Metrolist's
/// `ExpressiveMiniPlayerShape`.
///
/// At [smoothness] `0.0`, this behaves like a standard rounded rectangle;
/// at `0.6`, corners transition smoothly into straight edges.
class ExpressiveSquircleClipper extends CustomClipper<Path> {
  const ExpressiveSquircleClipper({
    required this.radius,
    this.smoothness = 0.6,
  });

  final double radius;
  final double smoothness;

  @override
  Path getClip(Size size) {
    if (size.isEmpty) return Path();
    final w = size.width;
    final h = size.height;
    final maxR = math.min(w, h) / 2.0;
    final r = radius.clamp(0.0, maxR);
    if (r <= 0.0) {
      return Path()..addRect(Offset.zero & size);
    }
    final s = smoothness.clamp(0.0, 1.0);
    // Smoothness extends the Bezier tangent lead-in along each edge,
    // matching Figma/M3-Expressive corner smoothing.
    final p = math.min(r * (1.0 + 0.35 * s), maxR);
    final handle = r * (0.5522847498 + 0.14 * s);

    return Path()
      ..moveTo(p, 0)
      ..lineTo(w - p, 0)
      ..cubicTo(w - p + handle, 0, w, p - handle, w, p)
      ..lineTo(w, h - p)
      ..cubicTo(w, h - p + handle, w - p + handle, h, w - p, h)
      ..lineTo(p, h)
      ..cubicTo(p - handle, h, 0, h - p + handle, 0, h - p)
      ..lineTo(0, p)
      ..cubicTo(0, p - handle, p - handle, 0, p, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant ExpressiveSquircleClipper oldClipper) =>
      oldClipper.radius != radius || oldClipper.smoothness != smoothness;
}
