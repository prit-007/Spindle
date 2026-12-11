import 'package:flutter/widgets.dart';

/// Wraps a scrollable child and enables one-handed reachability on tall mobile
/// screens.
///
/// When the user pulls down past the top scroll edge (overscroll), the entire
/// content slides down into the lower "thumb zone" of the screen so top-bar
/// controls become reachable with one thumb. Releasing or pulling back up
/// restores the content to its original position.
///
/// On wide screens (≥840dp), reachability is disabled and the child renders
/// normally.
class ReachabilityPullDown extends StatefulWidget {
  const ReachabilityPullDown({
    required this.child,
    this.threshold = 0.3, // fraction of screen height to trigger
    this.slideFraction = 0.5, // fraction of screen height to slide down
    super.key,
  });

  final Widget child;
  final double threshold;
  final double slideFraction;

  @override
  State<ReachabilityPullDown> createState() => _ReachabilityPullDownState();
}

class _ReachabilityPullDownState extends State<ReachabilityPullDown> {
  final ValueNotifier<double> _pullProgress = ValueNotifier<double>(0.0);
  bool _isReachabilityActive = false;

  @override
  void dispose() {
    _pullProgress.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return true;

    // Detect overscroll past the top edge (pixels < 0)
    if (metrics.pixels < 0 && metrics.extentAfter == metrics.extentInside) {
      // User is at the top and pulling down
      final pullAmount = -metrics.pixels;
      final progress =
          (pullAmount / (widget.threshold * 200.0)).clamp(0.0, 1.0);
      _pullProgress.value = progress;

      if (progress >= widget.threshold && !_isReachabilityActive) {
        _isReachabilityActive = true;
        _pullProgress.value = 1.0;
      }
    } else if (_isReachabilityActive) {
      // User has scrolled back into content; restore
      _isReachabilityActive = false;
      _pullProgress.value = 0.0;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;

    // On wide screens (≥840dp), reachability is disabled
    final isWide = screenHeight < 600 || screenWidth >= 840;

    if (isWide) {
      return NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: widget.child,
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: ValueListenableBuilder<double>(
        valueListenable: _pullProgress,
        builder: (context, progress, _) {
          final slideY = progress * screenHeight * widget.slideFraction;
          return Transform.translate(
            offset: Offset(0, slideY),
            child: widget.child,
          );
        },
      ),
    );
  }
}
