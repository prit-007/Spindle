import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Animated cassette (Walkman Retro) or vinyl platter (Studio/Metrolist) deck.
class RetroDeckWidget extends StatefulWidget {
  const RetroDeckWidget({
    required this.isCassette,
    required this.isPlaying,
    required this.progress,
    required this.accentColor,
    required this.title,
    super.key,
  });

  final bool isCassette;
  final bool isPlaying;
  final double progress;
  final Color accentColor;
  final String title;

  @override
  State<RetroDeckWidget> createState() => _RetroDeckWidgetState();
}

class _RetroDeckWidgetState extends State<RetroDeckWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.isPlaying) {
      _spinController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RetroDeckWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _spinController.repeat();
      } else {
        _spinController.stop();
      }
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _spinController,
        builder: (context, _) => CustomPaint(
          painter: _RetroDeckPainter(
            isCassette: widget.isCassette,
            angle: disableAnimations
                ? 0.0
                : _spinController.value * 2 * math.pi,
            progress: widget.progress.clamp(0.0, 1.0),
            accentColor: widget.accentColor,
            surfaceColor: colors.secondary,
            borderColor: colors.border,
            foregroundColor: colors.foreground,
            isPlaying: widget.isPlaying,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: colors.foreground.withValues(alpha: 0.65),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RetroDeckPainter extends CustomPainter {
  const _RetroDeckPainter({
    required this.isCassette,
    required this.angle,
    required this.progress,
    required this.accentColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.isPlaying,
  });

  final bool isCassette;
  final double angle;
  final double progress;
  final Color accentColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (isCassette) {
      _paintCassette(canvas, size);
    } else {
      _paintVinyl(canvas, size);
    }
  }

  void _paintCassette(Canvas canvas, Size size) {
    final shellRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, size.height * 0.16, size.width - 16, size.height * 0.68),
      const Radius.circular(18),
    );
    canvas.drawRRect(
      shellRect,
      Paint()..color = surfaceColor.withValues(alpha: 0.85),
    );
    canvas.drawRRect(
      shellRect,
      Paint()
        ..color = accentColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final centerY = size.height * 0.50;
    final leftX = size.width * 0.30;
    final rightX = size.width * 0.70;
    final maxTapeRadius = math.min(size.width, size.height) * 0.18;
    final minTapeRadius = maxTapeRadius * 0.45;
    final leftRadius =
        maxTapeRadius - (maxTapeRadius - minTapeRadius) * progress;
    final rightRadius =
        minTapeRadius + (maxTapeRadius - minTapeRadius) * progress;

    _drawReel(canvas, Offset(leftX, centerY), leftRadius, angle);
    _drawReel(canvas, Offset(rightX, centerY), rightRadius, angle);
  }

  void _drawReel(Canvas canvas, Offset center, double tapeRadius, double rot) {
    canvas.drawCircle(
      center,
      tapeRadius,
      Paint()..color = foregroundColor.withValues(alpha: 0.14),
    );
    final hubR = tapeRadius * 0.42;
    canvas.drawCircle(
      center,
      hubR,
      Paint()..color = accentColor.withValues(alpha: 0.85),
    );
    final spokePaint = Paint()
      ..color = surfaceColor
      ..strokeWidth = 2.0;
    for (var i = 0; i < 3; i++) {
      final a = rot + i * (2 * math.pi / 3);
      canvas.drawLine(
        center,
        Offset(center.dx + math.cos(a) * hubR, center.dy + math.sin(a) * hubR),
        spokePaint,
      );
    }
  }

  void _paintVinyl(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.46, size.height * 0.52);
    final radius = math.min(size.width, size.height) * 0.38;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF0E1015));
    final groovePaint = Paint()
      ..color = foregroundColor.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (var f = 0.48; f <= 0.92; f += 0.11) {
      canvas.drawCircle(center, radius * f, groovePaint);
    }
    canvas.drawCircle(center, radius * 0.30, Paint()..color = accentColor);
    canvas.drawCircle(center, 4, Paint()..color = surfaceColor);

    // Spinning strobe dot on label
    final dotPos = Offset(
      center.dx + math.cos(angle) * radius * 0.22,
      center.dy + math.sin(angle) * radius * 0.22,
    );
    canvas.drawCircle(dotPos, 2.5, Paint()..color = surfaceColor);

    // Tracking tonearm
    final pivot = Offset(size.width * 0.86, size.height * 0.18);
    final armAngle = isPlaying ? (0.42 + progress * 0.22) : 0.18;
    final tip = Offset(
      pivot.dx - math.sin(armAngle) * radius * 0.88,
      pivot.dy + math.cos(armAngle) * radius * 0.88,
    );
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = borderColor
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pivot, 6, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(_RetroDeckPainter oldDelegate) =>
      angle != oldDelegate.angle ||
      progress != oldDelegate.progress ||
      isCassette != oldDelegate.isCassette ||
      isPlaying != oldDelegate.isPlaying ||
      accentColor != oldDelegate.accentColor;
}
