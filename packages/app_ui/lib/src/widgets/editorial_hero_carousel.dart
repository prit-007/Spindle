import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/widgets/shared_artwork_hero.dart';

/// A single item in the editorial hero carousel.
class EditorialHeroItem {
  const EditorialHeroItem({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.subtitle,
    required this.metaBadge,
    this.artworkUri,
    this.thumbnailUri,
    this.isActive = false,
  });

  final String id;
  final String sourceId;
  final String title;
  final String subtitle;
  final String metaBadge;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final bool isActive;
}

/// Apple Music–inspired oversized hero cards (`196×244`, `radius: 22`) for
/// `HomeView`, complete with lossless fidelity badges, bottom gradient scrim,
/// and a solid filled play button.
///
/// Each card's artwork is wrapped in `SharedArtworkHero` scoped to
/// `HeroOrigin.homeHeroCarousel`, so tapping a card morphs smoothly into
/// `NowPlayingView` via the unified active-player hero tag.
class EditorialHeroCarousel extends StatelessWidget {
  const EditorialHeroCarousel({
    required this.items,
    required this.onOpenItem,
    required this.onPlayItem,
    this.enableHero = true,
    super.key,
  });

  final List<EditorialHeroItem> items;
  final ValueChanged<EditorialHeroItem> onOpenItem;
  final ValueChanged<EditorialHeroItem> onPlayItem;
  final bool enableHero;

  @override
  Widget build(BuildContext context) {
    final colors = FTheme.of(context).colors;
    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 244,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: items.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = items[index];
          return RepaintBoundary(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onOpenItem(item);
              },
              child: Container(
                width: 196,
                decoration: BoxDecoration(
                  color: colors.secondary,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: item.isActive
                        ? colors.primary.withValues(alpha: 0.55)
                        : colors.border,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SharedArtworkHero(
                      origin: HeroOrigin.homeHeroCarousel,
                      sourceId: item.sourceId,
                      entityId: item.id,
                      artworkUri: item.artworkUri,
                      thumbnailUri: item.thumbnailUri,
                      size: 244,
                      borderRadius: 22,
                      enableHero: enableHero,
                      active: item.isActive,
                    ),
                    // Bottom editorial scrim
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x14000000),
                            Color(0x55000000),
                            Color(0xEC090A0D),
                          ],
                          stops: [0.0, 0.48, 1.0],
                        ),
                      ),
                    ),
                    // Top-left fidelity / track-count pill
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0B0C10),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0x28FFFFFF),
                          ),
                        ),
                        child: Text(
                          item.metaBadge,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF4F4F6),
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    // Bottom title + solid primary Play button
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                    color: Color(0xFFFFFFFF),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xB8FFFFFF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const Key('editorial_hero_play_btn'),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onPlayItem(item);
                            },
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        colors.primary.withValues(alpha: 0.38),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: CustomPaint(
                                painter: _SolidTrianglePainter(
                                  color: colors.primaryForeground,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SolidTrianglePainter extends CustomPainter {
  const _SolidTrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.53;
    final cy = size.height * 0.50;
    const r = 6.5;
    final path = Path()
      ..moveTo(cx - r * 0.65, cy - r)
      ..lineTo(cx + r, cy)
      ..lineTo(cx - r * 0.65, cy + r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SolidTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
