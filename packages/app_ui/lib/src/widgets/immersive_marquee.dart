import 'dart:async';

import 'package:flutter/widgets.dart';

/// Scrolls overflowing single-line titles smoothly on the GPU compositor,
/// staying 100% static (zero tickers) when the text fits cleanly.
class ImmersiveMarquee extends StatefulWidget {
  const ImmersiveMarquee({
    required this.text,
    required this.style,
    required this.fadeColor,
    this.velocityPxPerSec = 32.0,
    this.pauseDuration = const Duration(seconds: 2),
    this.gap = 44.0,
    super.key,
  });

  final String text;
  final TextStyle style;
  final Color fadeColor;
  final double velocityPxPerSec;
  final Duration pauseDuration;
  final double gap;

  @override
  State<ImmersiveMarquee> createState() => _ImmersiveMarqueeState();
}

class _ImmersiveMarqueeState extends State<ImmersiveMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _pauseTimer;
  double _textWidth = 0.0;
  double _maxWidth = 0.0;

  bool get _shouldScroll =>
      _maxWidth.isFinite && _textWidth > _maxWidth && _maxWidth > 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _controller.value = 0.0;
          _scheduleNextCycle();
        }
      });
  }

  void _scheduleNextCycle() {
    _pauseTimer?.cancel();
    if (!_shouldScroll || !mounted) return;
    _pauseTimer = Timer(widget.pauseDuration, () {
      if (mounted && _shouldScroll) {
        unawaited(_controller.forward(from: 0.0));
      }
    });
  }

  void _syncMetrics(double maxWidth, TextDirection dir) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      maxLines: 1,
      textDirection: dir,
    )..layout();

    final nextTextW = painter.width;
    if ((nextTextW - _textWidth).abs() < 0.5 &&
        (maxWidth - _maxWidth).abs() < 0.5) {
      return;
    }

    _textWidth = nextTextW;
    _maxWidth = maxWidth;
    _pauseTimer?.cancel();
    _controller.stop();
    _controller.value = 0.0;

    if (_shouldScroll) {
      final distance = _textWidth + widget.gap;
      final ms = ((distance / widget.velocityPxPerSec) * 1000).round();
      _controller.duration = Duration(milliseconds: ms.clamp(1200, 30000));
      _scheduleNextCycle();
    }
  }

  @override
  void didUpdateWidget(covariant ImmersiveMarquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _textWidth = 0.0;
    }
  }

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dir = Directionality.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return LayoutBuilder(
      builder: (context, constraints) {
        _syncMetrics(constraints.maxWidth, dir);

        if (!_shouldScroll || disableAnimations) {
          return Text(
            widget.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        final travel = _textWidth + widget.gap;
        return ClipRect(
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              RepaintBoundary(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(-_controller.value * travel, 0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            child!,
                            if (_controller.isAnimating) ...[
                              SizedBox(width: widget.gap),
                              ExcludeSemantics(child: child),
                            ],
                          ],
                        ),
                      );
                    },
                    child: Text(widget.text, maxLines: 1, style: widget.style),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 22,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          widget.fadeColor.withValues(alpha: 0.0),
                          widget.fadeColor,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
