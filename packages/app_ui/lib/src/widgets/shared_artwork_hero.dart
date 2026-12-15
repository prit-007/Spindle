import 'package:flutter/widgets.dart';

import 'track_artwork.dart';

/// Identifies the origin surface so duplicate tracks on screen never collide.
enum HeroOrigin { miniPlayer, homeHeroCarousel, albumHeader, nowPlaying }

/// Builds a surface-scoped hero tag so the same track mounted simultaneously
/// in `HomeView`, `LibraryView` (kept alive inside `IndexedStack`), and
/// `MiniPlayer` never throws duplicate-tag errors.
///
/// MiniPlayer and NowPlaying share a unified active-session tag so tapping
/// the mini-player always morphs directly into the Now Playing stage.
String buildArtworkHeroTag({
  required HeroOrigin origin,
  required String sourceId,
  required String entityId,
}) {
  // MiniPlayer and NowPlaying share a unified active-session tag so tapping
  // the mini-player always morphs directly into the Now Playing stage.
  if (origin == HeroOrigin.miniPlayer || origin == HeroOrigin.nowPlaying) {
    return 'hero_active_player_${sourceId}_$entityId';
  }
  return 'hero_${origin.name}_${sourceId}_$entityId';
}

/// Surface-scoped shared-element artwork hero that safely morphs between
/// MiniPlayer, HomeView editorial cards, and NowPlayingView without
/// duplicate-tag collisions in an `IndexedStack` shell.
///
/// The `flightShuttleBuilder` interpolates `BorderRadius.lerp` and elevation
/// smoothly across every frame of the flight, preventing hard corner snapping
/// when artwork radii differ between surfaces (e.g. 12px mini-player vs
/// 20px home card vs 24px now-playing).
class SharedArtworkHero extends StatelessWidget {
  const SharedArtworkHero({
    required this.origin,
    required this.sourceId,
    required this.entityId,
    required this.artworkUri,
    this.thumbnailUri,
    required this.size,
    required this.borderRadius,
    this.enableHero = true,
    this.active = false,
    this.shadowColor,
    super.key,
  });

  final HeroOrigin origin;
  final String sourceId;
  final String entityId;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final double size;
  final double borderRadius;
  final bool enableHero;
  final bool active;
  final Color? shadowColor;

  @override
  Widget build(BuildContext context) {
    final tag = buildArtworkHeroTag(
      origin: origin,
      sourceId: sourceId,
      entityId: entityId,
    );

    final child = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: shadowColor == null
              ? null
              : [
                  BoxShadow(
                    color: shadowColor!,
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
        ),
        child: TrackArtwork(
          uri: artworkUri,
          thumbnailUri: thumbnailUri,
          size: size,
          borderRadius: borderRadius,
          active: active,
        ),
      ),
    );

    if (!enableHero) return child;

    return Hero(
      tag: tag,
      createRectTween: (Rect? begin, Rect? end) =>
          RectTween(begin: begin, end: end),
      flightShuttleBuilder:
          (
            BuildContext flightContext,
            Animation<double> animation,
            HeroFlightDirection flightDirection,
            BuildContext fromHeroContext,
            BuildContext toHeroContext,
          ) {
            final fromHero = fromHeroContext.widget as Hero;
            final toHero = toHeroContext.widget as Hero;
            final startRadius = flightDirection == HeroFlightDirection.push
                ? borderRadius
                : 24.0;
            final endRadius = flightDirection == HeroFlightDirection.push
                ? 24.0
                : borderRadius;
            return _HeroFlightShuttle(
              animation: animation,
              flightDirection: flightDirection,
              fromHeroChild: fromHero.child,
              toHeroChild: toHero.child,
              startRadius: startRadius,
              endRadius: endRadius,
            );
          },
      child: child,
    );
  }
}

/// Animates the border-radius interpolation during a hero flight so corner
/// radii transition smoothly between surfaces (e.g. 12px mini-player to
/// 24px now-playing).
class _HeroFlightShuttle extends AnimatedWidget {
  const _HeroFlightShuttle({
    required Animation<double> animation,
    required this.flightDirection,
    required this.fromHeroChild,
    required this.toHeroChild,
    required this.startRadius,
    required this.endRadius,
  }) : super(listenable: animation);

  final HeroFlightDirection flightDirection;
  final Widget? fromHeroChild;
  final Widget? toHeroChild;
  final double startRadius;
  final double endRadius;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final currentRadius =
        lerpDouble(startRadius, endRadius, curved.value) ?? startRadius;
    return ClipRRect(
      borderRadius: BorderRadius.circular(currentRadius),
      child: flightDirection == HeroFlightDirection.push
          ? toHeroChild
          : fromHeroChild,
    );
  }
}

double? lerpDouble(double a, double b, double t) => a + (b - a) * t;
