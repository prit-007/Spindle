import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/generative_mix_cover.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Editorial & Bento Home Dashboard: time-aware greeting, stadium mood/filter
/// pills, Jump Back In bento grid, 4-row Quick Picks matrix, On Rotation album
/// carousel, and Sonic Mixes with custom-painted geometric covers.
class HomeView extends StatefulWidget {
  const HomeView({
    required this.controller,
    required this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks) onOpenAlbum;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String _selectedFilter = 'All';

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Morning Session';
    if (hour >= 12 && hour < 17) return 'Afternoon Session';
    if (hour >= 17 && hour < 22) return 'Evening Session';
    return 'Late Night Rotation';
  }

  List<String> _filters(List<Track> tracks) {
    final genres = <String>{};
    for (final t in tracks) {
      final g = t.genre?.trim();
      if (g != null && g.isNotEmpty) {
        genres.add(g);
        if (genres.length >= 4) break;
      }
    }
    return [
      'All',
      'Quick Mix',
      'Recently Added',
      'Lossless / Hi-Res',
      ...genres,
    ];
  }

  List<Track> _applyFilter(List<Track> tracks) {
    switch (_selectedFilter) {
      case 'All':
        return tracks;
      case 'Quick Mix':
        return tracks.reversed.toList(growable: false);
      case 'Recently Added':
        return tracks.reversed.take(24).toList(growable: false);
      case 'Lossless / Hi-Res':
        final hiRes = tracks.where((t) {
          final fmt = t.format?.toUpperCase() ?? '';
          return fmt == 'FLAC' ||
              fmt == 'WAV' ||
              fmt == 'ALAC' ||
              (t.sampleRate ?? 0) > 44100;
        }).toList(growable: false);
        return hiRes.isEmpty ? tracks : hiRes;
      default:
        final matching = tracks
            .where(
              (t) =>
                  (t.genre?.toLowerCase() ?? '') ==
                  _selectedFilter.toLowerCase(),
            )
            .toList(growable: false);
        return matching.isEmpty ? tracks : matching;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final allTracks = widget.controller.libraryTracks;
        final tracks = _applyFilter(allTracks);
        final recent = widget.controller.recentlyPlayed;
        final aiPicks = widget.controller.aiRecommendations;
        final suggested = widget.controller.suggestedTracks;
        final width = MediaQuery.sizeOf(context).width;
        final wide = width >= 840;

        final albums = <String, List<Track>>{};
        final artists = <String>{};
        for (final t in tracks) {
          artists.add(t.artist);
          final albumName = (t.album?.trim().isNotEmpty ?? false)
              ? t.album!
              : 'Singles & Unknown Album';
          albums.putIfAbsent(albumName, () => <Track>[]).add(t);
        }
        final albumEntries = albums.entries.toList();
        final filters = _filters(allTracks);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _header(context, allTracks.length, albums.length, artists.length),
                const SizedBox(height: 14),
                _filterPillStrip(context, filters),
                const SizedBox(height: 18),
                if (albumEntries.isNotEmpty) ...[
                  _sectionLabel(context, 'JUMP BACK IN'),
                  const SizedBox(height: 10),
                  _bentoGrid(context, albumEntries, wide: wide),
                  const SizedBox(height: 22),
                ],
                if (tracks.isNotEmpty) ...[
                  _sectionLabel(context, 'QUICK PICKS'),
                  const SizedBox(height: 10),
                  _quickPicksMatrix(context, tracks),
                  const SizedBox(height: 22),
                ],
                if (albumEntries.isNotEmpty) ...[
                  _sectionLabel(context, 'ON ROTATION'),
                  const SizedBox(height: 10),
                  _onRotationCarousel(context, albumEntries),
                  const SizedBox(height: 22),
                ],
                if (tracks.isNotEmpty) ...[
                  _sectionLabel(context, 'SONIC MIXES'),
                  const SizedBox(height: 10),
                  _sonicMixesShelf(context, tracks, recent),
                ],
                if (aiPicks.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _sectionLabel(context, 'AI PICKS FOR YOU'),
                  const SizedBox(height: 10),
                  _suggestedOnlineShelf(context, aiPicks),
                ],
                if (suggested.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _sectionLabel(context, 'AUTO-SUGGESTED ONLINE'),
                  const SizedBox(height: 10),
                  _suggestedOnlineShelf(context, suggested),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(
    BuildContext context,
    int trackCount,
    int albumCount,
    int artistCount,
  ) {
    final colors = context.theme.colors;
    return GlassSurface(
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'YOUR COLLECTION',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _greeting(),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$trackCount tracks • $albumCount albums • $artistCount artists',
                style: TextStyle(
                  fontSize: 13,
                  color: colors.mutedForeground,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.controller.canRescanLibrary)
                FButton.icon(
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  onPress: widget.controller.rescanLibrary,
                  child: const Icon(FLucideIcons.refreshCw, size: 16),
                ),
              FButton(
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.radio, size: 16),
                onPress: () => widget.controller.startRadio(),
                child: const Text('Radio'),
              ),
              FButton(
                variant: FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.shuffle, size: 16),
                onPress: () => widget.controller.playAll(shuffle: true),
                child: const Text('Shuffle'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterPillStrip(BuildContext context, List<String> filters) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = filters[index];
          final selected = _selectedFilter == label;
          return FButton(
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            variant: selected ? FButtonVariant.primary : FButtonVariant.outline,
            onPress: () => setState(() => _selectedFilter = label),
            child: Text(label),
          );
        },
      ),
    );
  }

  Widget _bentoGrid(
    BuildContext context,
    List<MapEntry<String, List<Track>>> albums, {
    required bool wide,
  }) {
    final colors = context.theme.colors;
    final items = albums.take(6).toList(growable: false);
    final columns = wide ? 3 : 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final entry in items)
              GestureDetector(
                onTap: () => widget.onOpenAlbum(entry.key, entry.value),
                child: SizedBox(
                  width: tileWidth,
                  height: 58,
                  child: GlassSurface(
                    borderRadius: BorderRadius.circular(14),
                    child: Row(
                      children: [
                        TrackArtwork(
                          uri: widget.controller
                              .resolvedArtworkUri(entry.value.first),
                          size: 58,
                          borderRadius: 12,
                          colorSeed: entry.key,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            entry.key,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Icon(
                            FLucideIcons.play,
                            size: 14,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _quickPicksMatrix(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final pageCount = math.min(4, (tracks.length / 4).ceil());
    final height = math.min(4, tracks.length) * 78.0;
    return SizedBox(
      height: height,
      child: PageView.builder(
        itemCount: pageCount,
        itemBuilder: (context, page) {
          final start = page * 4;
          final slice = tracks.skip(start).take(4).toList(growable: false);
          return ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: slice.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, i) => FTile(
              prefix: TrackArtwork(
                uri: widget.controller.resolvedArtworkUri(slice[i]),
                size: 42,
                borderRadius: 10,
                colorSeed: slice[i].album ?? slice[i].artist,
              ),
              title: Text(
                slice[i].title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                slice[i].artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.mutedForeground),
              ),
              suffix: FPopoverMenu(
                menu: [
                  FItemGroup(
                    children: [
                      FItem(
                        prefix: const Icon(FLucideIcons.listPlus, size: 15),
                        title: const Text('Play next'),
                        onPress: () => widget.controller.playNext(slice[i]),
                      ),
                      FItem(
                        prefix: const Icon(FLucideIcons.plus, size: 15),
                        title: const Text('Add to queue'),
                        onPress: () => widget.controller.addToQueue(slice[i]),
                      ),
                      FItem(
                        prefix: const Icon(FLucideIcons.radio, size: 15),
                        title: const Text('Start radio'),
                        onPress: () =>
                            widget.controller.startRadio(seed: slice[i]),
                      ),
                    ],
                  ),
                ],
                builder: (context, popoverController, _) => FButton.icon(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.xs,
                  onPress: popoverController.toggle,
                  child: const Icon(FLucideIcons.ellipsisVertical, size: 16),
                ),
              ),
              onPress: () => widget.controller.playTrack(slice[i]),
            ),
          );
        },
      ),
    );
  }

  Widget _onRotationCarousel(
    BuildContext context,
    List<MapEntry<String, List<Track>>> albums,
  ) {
    final colors = context.theme.colors;
    return SizedBox(
      height: 236,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final entry = albums[index];
          return GestureDetector(
            onTap: () => widget.onOpenAlbum(entry.key, entry.value),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                width: 204,
                height: 236,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TrackArtwork(
                      uri: widget.controller
                          .resolvedArtworkUri(entry.value.first),
                      size: 236,
                      borderRadius: 22,
                      colorSeed: entry.key,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0x00000000),
                            colors.background.withValues(alpha: 0.92),
                          ],
                          stops: const [0.42, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 14,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  entry.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${entry.value.length} tracks',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () => widget.controller
                                .playTracks(entry.value, startIndex: 0),
                            child: GlassSurface(
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.all(8),
                              child: const Icon(FLucideIcons.play, size: 16),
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

  Widget _sonicMixesShelf(
    BuildContext context,
    List<Track> tracks,
    List<Track> recent,
  ) {
    final colors = context.theme.colors;
    final mixes = <({String title, String subtitle, List<Track> items, Color color})>[
      (
        title: 'Heavy Rotation',
        subtitle: 'Your most revisited cuts',
        items: recent.isNotEmpty ? recent : tracks.take(10).toList(),
        color: colors.primary,
      ),
      (
        title: 'Deep Cuts',
        subtitle: 'Rediscover quiet gems',
        items: tracks.reversed.take(12).toList(),
        color: const Color(0xFF38BDF8),
      ),
      (
        title: '24-Bit Showcase',
        subtitle: 'Lossless & high-rate audio',
        items: tracks.take(12).toList(),
        color: const Color(0xFFA855F7),
      ),
    ];

    return SizedBox(
      height: 154,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: mixes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final mix = mixes[index];
          return GestureDetector(
            onTap: () => widget.controller.playTracks(mix.items, startIndex: 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 154,
                height: 154,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: GenerativeMixCoverPainter(
                        accent: mix.color,
                        seed: mix.title.hashCode,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            mix.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            mix.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.foreground.withValues(alpha: 0.78),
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

  Widget _suggestedOnlineShelf(BuildContext context, List<Track> suggested) {
    final colors = context.theme.colors;
    return SizedBox(
      height: 174,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: suggested.length.clamp(0, 15),
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final track = suggested[index];
          return GestureDetector(
            onTap: () => widget.controller.playTrack(track),
            child: SizedBox(
              width: 136,
              child: GlassSurface(
                borderRadius: BorderRadius.circular(16),
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TrackArtwork(
                      uri: widget.controller.resolvedArtworkUri(track),
                      size: 112,
                      borderRadius: 12,
                      colorSeed: track.title,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.mutedForeground,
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

  Widget _sectionLabel(BuildContext context, String title) => Text(
    title,
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
      color: context.theme.colors.mutedForeground,
    ),
  );
}
