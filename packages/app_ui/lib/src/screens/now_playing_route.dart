import 'package:flutter/widgets.dart';

/// A non-opaque `PageRouteBuilder` for `NowPlayingView` that activates the
/// `SharedArtworkHero` morph flight from `MiniPlayer` while keeping the
/// underlying `HomeView`/`LibraryView` visible during vertical drag-to-dismiss.
///
/// Because `opaque: false`, the route does not cover the screen completely,
/// so the hero flight from MiniPlayer's `hero_active_player_` tag runs
/// smoothly into NowPlayingView's matching tag without snapping corner radii.
class NowPlayingPageRoute<T> extends PageRouteBuilder<T> {
  NowPlayingPageRoute({
    required WidgetBuilder builder,
    bool reducedMotion = false,
  }) : super(
          opaque: false,
          barrierDismissible: false,
          transitionDuration: reducedMotion
              ? const Duration(milliseconds: 120)
              : const Duration(milliseconds: 340),
          reverseTransitionDuration: reducedMotion
              ? const Duration(milliseconds: 120)
              : const Duration(milliseconds: 280),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: child,
            );
          },
        );
}
