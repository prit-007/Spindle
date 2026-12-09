import 'package:flutter/widgets.dart';

/// Solid filled rounded-triangle Play icon for primary transport controls.
class SolidPlayIcon extends StatelessWidget {
  const SolidPlayIcon({
    required this.size,
    required this.color,
    super.key,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SolidPlayPainter(color: color),
    );
  }
}

class _SolidPlayPainter extends CustomPainter {
  const _SolidPlayPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.26, h * 0.16)
      ..lineTo(w * 0.84, h * 0.50)
      ..lineTo(w * 0.26, h * 0.84)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SolidPlayPainter oldDelegate) =>
      color != oldDelegate.color;
}
