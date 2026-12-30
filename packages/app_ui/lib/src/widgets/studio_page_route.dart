import 'package:app_ui/src/theme/studio_motion.dart';
import 'package:flutter/widgets.dart';

/// Unified expressive page transition for Studio sub-pages:
/// - Incoming (`animation`): `StudioMotion.fastEffectsCurve` fade + optional
///   origin-aware scale expansion (`0.94 -> 1.0`, or subtle `0.03 -> 0` slide).
/// - Outgoing (`secondaryAnimation`): subtle scale (`1.0 -> 0.96`), dim
///   (`1.0 -> 0.85`), and `-0.02` horizontal parallax.
/// - Interactive edge-swipe back gesture when `!isFirst && canPop`.
///
/// Respects [MediaQuery.disableAnimationsOf] so reduced-motion users get an
/// instant transition.
class StudioPageRoute<T> extends PageRouteBuilder<T> {
  StudioPageRoute({
    required WidgetBuilder builder,
    Alignment? origin,
    super.settings,
  }) : super(
         transitionDuration: const Duration(milliseconds: 240),
         reverseTransitionDuration: const Duration(milliseconds: 200),
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           final route = ModalRoute.of(context);
           final canSwipeBack = route != null && !route.isFirst && route.canPop;
           final content = canSwipeBack
               ? _EdgeSwipeBackOverlay(
                   onPop: () => Navigator.of(context).maybePop(),
                   child: child,
                 )
               : child;

           if (MediaQuery.disableAnimationsOf(context)) {
             return content;
           }
           final incoming = CurvedAnimation(
             parent: animation,
             curve: StudioMotion.fastEffectsCurve,
             reverseCurve: Curves.easeInCubic,
           );
           final outgoing = CurvedAnimation(
             parent: secondaryAnimation,
             curve: StudioMotion.fastEffectsCurve,
             reverseCurve: Curves.easeInCubic,
           );

           Widget current = content;
           if (origin != null) {
             current = ScaleTransition(
               scale: Tween<double>(begin: 0.94, end: 1.0).animate(incoming),
               alignment: origin,
               child: current,
             );
           } else {
             current = SlideTransition(
               position: Tween<Offset>(
                 begin: const Offset(0.03, 0),
                 end: Offset.zero,
               ).animate(incoming),
               child: current,
             );
           }

           current = FadeTransition(opacity: incoming, child: current);

           // Outgoing page subtly recedes when another route is pushed on top.
           return FadeTransition(
             opacity: Tween<double>(begin: 1.0, end: 0.85).animate(outgoing),
             child: SlideTransition(
               position: Tween<Offset>(
                 begin: Offset.zero,
                 end: const Offset(-0.02, 0),
               ).animate(outgoing),
               child: ScaleTransition(
                 scale: Tween<double>(begin: 1.0, end: 0.96).animate(outgoing),
                 child: current,
               ),
             ),
           );
         },
       );

  /// Computes a normalized [Alignment] in `[-1, 1]` from a tapped widget's
  /// [BuildContext] for origin-aware page expansion.
  static Alignment? originFromContext(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final size = MediaQuery.maybeSizeOf(context);
    if (size == null || size.width <= 0 || size.height <= 0) return null;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    return Alignment(
      ((center.dx / size.width) * 2.0 - 1.0).clamp(-1.0, 1.0),
      ((center.dy / size.height) * 2.0 - 1.0).clamp(-1.0, 1.0),
    );
  }
}

class _EdgeSwipeBackOverlay extends StatefulWidget {
  const _EdgeSwipeBackOverlay({required this.onPop, required this.child});

  final VoidCallback onPop;
  final Widget child;

  @override
  State<_EdgeSwipeBackOverlay> createState() => _EdgeSwipeBackOverlayState();
}

class _EdgeSwipeBackOverlayState extends State<_EdgeSwipeBackOverlay> {
  double _dragDistance = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _dragDistance = 0,
            onHorizontalDragUpdate: (d) => _dragDistance += d.delta.dx,
            onHorizontalDragEnd: (d) {
              final vel = d.primaryVelocity ?? 0;
              if (_dragDistance > 56 || vel > 450) {
                widget.onPop();
              }
              _dragDistance = 0;
            },
          ),
        ),
      ],
    );
  }
}
