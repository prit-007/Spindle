import 'dart:async';

import 'package:flutter/widgets.dart';

/// Smoothly scrolls [text] horizontally only when it overflows its available
/// width, pausing briefly at the start before looping.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    this.style,
    this.gap = 36.0,
    this.velocityPxPerSec = 34.0,
    this.pauseDuration = const Duration(milliseconds: 1400),
    this.textAlign = TextAlign.start,
    super.key,
  });

  final String text;
  final TextStyle? style;
  final double gap;
  final double velocityPxPerSec;
  final Duration pauseDuration;
  final TextAlign textAlign;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _pauseTimer;
  double _scrollDistance = 0;
  bool _needsScroll = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && _needsScroll) {
          _controller.value = 0;
          _scheduleStart();
        }
      });
  }

  void _scheduleStart() {
    _pauseTimer?.cancel();
    if (!_needsScroll || !mounted) return;
    _pauseTimer = Timer(widget.pauseDuration, () {
      if (mounted && _needsScroll && !_controller.isAnimating) {
        _controller.forward(from: 0);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _pauseTimer?.cancel();
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _syncScrollMetrics(double textWidth, double maxWidth, bool disabled) {
    final shouldScroll =
        !disabled &&
        maxWidth.isFinite &&
        maxWidth > 0 &&
        textWidth > maxWidth + 1;
    final dist = shouldScroll ? textWidth + widget.gap : 0.0;
    if (shouldScroll == _needsScroll && (dist - _scrollDistance).abs() < 0.5) {
      return;
    }
    _needsScroll = shouldScroll;
    _scrollDistance = dist;
    _pauseTimer?.cancel();
    _controller.stop();
    _controller.value = 0;
    if (shouldScroll) {
      final ms = ((dist / widget.velocityPxPerSec) * 1000).round().clamp(
        1200,
        30000,
      );
      _controller.duration = Duration(milliseconds: ms);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleStart());
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style
        .merge(widget.style);
    final disabled = MediaQuery.disableAnimationsOf(context);
    final dir = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: effectiveStyle),
          maxLines: 1,
          textDirection: dir,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();

        final textWidth = painter.width;
        _syncScrollMetrics(textWidth, constraints.maxWidth, disabled);

        if (!_needsScroll) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: widget.textAlign,
            style: effectiveStyle,
          );
        }

        return ClipRect(
          child: SizedBox(
            height: painter.height,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final dx = -_controller.value * _scrollDistance;
                return OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 0,
                  maxWidth: double.infinity,
                  child: Transform.translate(
                    offset: Offset(dx, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.text, maxLines: 1, style: effectiveStyle),
                        SizedBox(width: widget.gap),
                        Text(widget.text, maxLines: 1, style: effectiveStyle),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
