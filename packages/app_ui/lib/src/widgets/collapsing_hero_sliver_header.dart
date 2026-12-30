import 'package:flutter/widgets.dart';

/// Reusable collapsing sliver header for detail views (`AlbumView`, `ArtistView`,
/// `PlaylistView`) using pure Flutter slivers without Material dependencies.
class CollapsingHeroSliverHeader extends StatelessWidget {
  const CollapsingHeroSliverHeader({
    required this.expandedHeight,
    required this.collapsedHeight,
    required this.builder,
    super.key,
  });

  final double expandedHeight;
  final double collapsedHeight;
  final Widget Function(BuildContext context, double collapseProgress) builder;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: false,
      delegate: _CollapsingHeroDelegate(
        expandedHeight: expandedHeight,
        collapsedHeight: collapsedHeight,
        builder: builder,
      ),
    );
  }
}

class _CollapsingHeroDelegate extends SliverPersistentHeaderDelegate {
  const _CollapsingHeroDelegate({
    required this.expandedHeight,
    required this.collapsedHeight,
    required this.builder,
  });

  final double expandedHeight;
  final double collapsedHeight;
  final Widget Function(BuildContext context, double collapseProgress) builder;

  @override
  double get minExtent => collapsedHeight;

  @override
  double get maxExtent => expandedHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final span = (maxExtent - minExtent).clamp(1.0, double.infinity);
    final progress = (shrinkOffset / span).clamp(0.0, 1.0);
    return ClipRect(
      child: Opacity(
        opacity: (1.0 - progress * 0.45).clamp(0.0, 1.0),
        child: builder(context, progress),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CollapsingHeroDelegate oldDelegate) =>
      oldDelegate.expandedHeight != expandedHeight ||
      oldDelegate.collapsedHeight != collapsedHeight;
}
