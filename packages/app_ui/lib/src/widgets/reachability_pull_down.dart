import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Wraps a scrollable child and enables one-handed reachability on tall mobile
/// screens.
///
/// Pulling down past the top scroll edge slides content toward the thumb zone
/// with logarithmic damping. Releasing springs it back.
class ReachabilityPullDown extends StatefulWidget {
  const ReachabilityPullDown({
    required this.child,
    this.maxPullDistance = 140.0,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final double maxPullDistance;
  final bool enabled;

  @override
  State<ReachabilityPullDown> createState() => _ReachabilityPullDownState();
}

class _ReachabilityPullDownState extends State<ReachabilityPullDown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _springBackController;
  double _rawPull = 0.0;
  double _visualOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _springBackController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          setState(() {
            _visualOffset = _rawPull * (1.0 - _springBackController.value);
            if (_springBackController.isCompleted) {
              _rawPull = 0.0;
              _visualOffset = 0.0;
            }
          });
        });
  }

  double _dampedOffset(double raw) {
    if (raw <= 0) return 0.0;
    return widget.maxPullDistance *
        (1.0 - math.exp(-raw / widget.maxPullDistance));
  }

  void _accumulatePull(double delta) {
    if (!widget.enabled || delta <= 0) return;
    _springBackController.stop();
    setState(() {
      _rawPull += delta;
      _visualOffset = _dampedOffset(_rawPull);
    });
  }

  void _releasePull() {
    if (_rawPull <= 0) return;
    _springBackController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _springBackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isWide = screenHeight < 600 || screenWidth >= 840;
    if (isWide || !widget.enabled) {
      return widget.child;
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis != Axis.vertical) return false;
        if (notification is OverscrollNotification &&
            notification.overscroll < 0) {
          _accumulatePull(-notification.overscroll);
        } else if (notification is ScrollUpdateNotification &&
            notification.metrics.pixels < 0) {
          _accumulatePull(-notification.metrics.pixels);
        } else if (notification is ScrollEndNotification) {
          _releasePull();
        }
        return false;
      },
      child: Transform.translate(
        key: const ValueKey('reachability_pull_transform'),
        offset: Offset(0, _visualOffset),
        child: widget.child,
      ),
    );
  }
}
