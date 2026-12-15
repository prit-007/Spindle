import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Captures the global screen bounds of [context]'s render object.
Rect? captureSourceRect(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  return topLeft & renderObject.size;
}

/// Full-screen page route used by Now Playing and other section surfaces.
///
/// The transition is deliberately GPU-cheap: an opacity fade plus a small
/// upward slide. It uses only composited transforms, so no offscreen
/// `saveLayer` is allocated per animation frame (a dynamic full-screen
/// `ClipRRect` around a laid-out `OverflowBox` did exactly that and caused
/// multi-hundred-millisecond pop freezes on Android GPUs).
///
/// The artwork expansion is handled by `SharedArtworkHero`, whose flight runs
/// in the navigator overlay and is independent of this route's transition.
class SectionMorphRoute<T> extends PageRouteBuilder<T> {
  SectionMorphRoute({
    required this.destinationBuilder,
    this.reducedMotion = false,
  }) : super(
          opaque: true,
          barrierDismissible: false,
          maintainState: true,
          transitionDuration: reducedMotion
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 360),
          reverseTransitionDuration: reducedMotion
              ? const Duration(milliseconds: 120)
              : const Duration(milliseconds: 300),
          pageBuilder: (context, animation, secondaryAnimation) =>
              destinationBuilder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );

            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.06),
                  end: Offset.zero,
                ).animate(curved),
                child: ColoredBox(
                  color: FTheme.of(context).colors.background,
                  child: child,
                ),
              ),
            );
          },
        );

  final bool reducedMotion;
  final WidgetBuilder destinationBuilder;
}
