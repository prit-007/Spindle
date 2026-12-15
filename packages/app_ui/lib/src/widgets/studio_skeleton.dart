import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Base skeleton block driven by [FTheme.of(context).colors].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width,
    required this.height,
    this.borderRadius = 8,
    super.key,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
    );
  }
}

/// Token-driven shimmer wrapper isolated in a [RepaintBoundary].
///
/// Automatically disables animation ticks when [liteMode] is `true` or
/// `MediaQuery.disableAnimationsOf(context)` is enabled.
class StudioShimmer extends StatefulWidget {
  const StudioShimmer({required this.child, this.liteMode = false, super.key});

  final Widget child;
  final bool liteMode;

  @override
  State<StudioShimmer> createState() => _StudioShimmerState();
}

class _StudioShimmerState extends State<StudioShimmer>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool _shouldAnimate(BuildContext context) =>
      !widget.liteMode && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant StudioShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.liteMode != widget.liteMode) {
      _syncController();
    }
  }

  void _syncController() {
    if (_shouldAnimate(context)) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      )..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return RepaintBoundary(child: widget.child);
    }
    final colors = context.theme.colors;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: controller,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeInOutSine.transform(controller.value);
          final slide = -1.2 + t * 2.4;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment(slide - 0.6, -0.32),
              end: Alignment(slide + 0.6, 0.32),
              colors: [
                colors.secondary.withValues(alpha: 0.0),
                colors.foreground.withValues(alpha: 0.09),
                colors.secondary.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

/// Cold-boot skeleton mirroring [HomeView] geometry with zero layout shift.
class HomeDashboardSkeleton extends StatelessWidget {
  const HomeDashboardSkeleton({this.liteMode = false, super.key});

  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final columns = wide ? 3 : 2;
    return StudioShimmer(
      liteMode: liteMode,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // Editorial header placeholder matching HomeView _header height
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 96, height: 12, borderRadius: 4),
                      SizedBox(height: 6),
                      SkeletonBox(width: 190, height: 24, borderRadius: 6),
                    ],
                  ),
                  SkeletonBox(width: 112, height: 32, borderRadius: 999),
                ],
              ),
              const SizedBox(height: 14),
              // Mood Strip
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 6,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, _) => const SkeletonBox(
                    width: 82,
                    height: 32,
                    borderRadius: 999,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const SkeletonBox(width: 110, height: 12, borderRadius: 4),
              const SizedBox(height: 10),
              // Jump Back In Bento Grid (2x3 or 3x2)
              LayoutBuilder(
                builder: (context, constraints) {
                  const spacing = 10.0;
                  final tileWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (var i = 0; i < 6; i++)
                        SizedBox(
                          width: tileWidth,
                          height: 58,
                          child: Row(
                            children: const [
                              SkeletonBox(
                                width: 58,
                                height: 58,
                                borderRadius: 12,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SkeletonBox(width: 90, height: 12),
                                    SizedBox(height: 6),
                                    SkeletonBox(width: 56, height: 10),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              const SkeletonBox(width: 98, height: 12, borderRadius: 4),
              const SizedBox(height: 10),
              // Quick Picks 4-row Matrix
              for (var i = 0; i < 4; i++) ...[
                Row(
                  children: const [
                    SkeletonBox(width: 44, height: 44, borderRadius: 10),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 160, height: 13),
                          SizedBox(height: 6),
                          SkeletonBox(width: 110, height: 11),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    SkeletonBox(width: 48, height: 20, borderRadius: 999),
                  ],
                ),
                if (i < 3) const SizedBox(height: 14),
              ],
              const SizedBox(height: 22),
              const SkeletonBox(width: 120, height: 12, borderRadius: 4),
              const SizedBox(height: 10),
              // AI Mood Mixes shelf
              SizedBox(
                height: 154,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 4,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, _) => const SkeletonBox(
                    width: 154,
                    height: 154,
                    borderRadius: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton rows matching [LibraryView] / [SearchView] `FTile` geometry.
class TrackListSkeleton extends StatelessWidget {
  const TrackListSkeleton({
    this.itemCount = 10,
    this.liteMode = false,
    super.key,
  });

  final int itemCount;
  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    return StudioShimmer(
      liteMode: liteMode,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: const [
              SkeletonBox(width: 42, height: 42, borderRadius: 6),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 180, height: 13),
                    SizedBox(height: 6),
                    SkeletonBox(width: 120, height: 11),
                  ],
                ),
              ),
              SizedBox(width: 12),
              SkeletonBox(width: 36, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton grid matching [LibraryView] `Albums` tab geometry.
class AlbumGridSkeleton extends StatelessWidget {
  const AlbumGridSkeleton({
    this.itemCount = 6,
    this.liteMode = false,
    super.key,
  });

  final int itemCount;
  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    return StudioShimmer(
      liteMode: liteMode,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: itemCount,
        itemBuilder: (_, _) => FCard(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Expanded(
                  child: SkeletonBox(
                    width: double.infinity,
                    height: 132,
                    borderRadius: 10,
                  ),
                ),
                SizedBox(height: 10),
                SkeletonBox(width: 110, height: 13),
                SizedBox(height: 6),
                SkeletonBox(width: 78, height: 11),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Staggered lyric-line skeleton bars shown under the lyrics loader.
class LyricsSkeleton extends StatelessWidget {
  const LyricsSkeleton({this.liteMode = false, super.key});

  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    const widths = <double>[0.60, 0.85, 0.72, 0.50];
    return StudioShimmer(
      liteMode: liteMode,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = math.max(120.0, constraints.maxWidth);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widths.length; i++) ...[
                SkeletonBox(
                  width: maxW * widths[i],
                  height: 16,
                  borderRadius: 999,
                ),
                if (i < widths.length - 1) const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Skeleton mirroring [PluginsView] header, 2x2 plugin cards, and priority panel.
class PluginsPageSkeleton extends StatelessWidget {
  const PluginsPageSkeleton({this.liteMode = false, super.key});

  final bool liteMode;

  @override
  Widget build(BuildContext context) {
    return StudioShimmer(
      liteMode: liteMode,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 120, height: 11, borderRadius: 4),
                        SizedBox(height: 6),
                        SkeletonBox(width: 140, height: 24, borderRadius: 6),
                      ],
                    ),
                    SkeletonBox(width: 110, height: 32, borderRadius: 999),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 420,
                          mainAxisExtent: 136,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: 4,
                    itemBuilder: (_, _) => FCard(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: const [
                                SkeletonBox(
                                  width: 40,
                                  height: 40,
                                  borderRadius: 10,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SkeletonBox(width: 120, height: 14),
                                      SizedBox(height: 6),
                                      SkeletonBox(width: 80, height: 11),
                                    ],
                                  ),
                                ),
                                SkeletonBox(
                                  width: 40,
                                  height: 22,
                                  borderRadius: 999,
                                ),
                              ],
                            ),
                            const Spacer(),
                            Row(
                              children: const [
                                SkeletonBox(
                                  width: 60,
                                  height: 18,
                                  borderRadius: 999,
                                ),
                                SizedBox(width: 6),
                                SkeletonBox(
                                  width: 68,
                                  height: 18,
                                  borderRadius: 999,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
