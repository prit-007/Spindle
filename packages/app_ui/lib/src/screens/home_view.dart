import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:local_ai/local_ai.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/for_you_view.dart';
import 'package:app_ui/src/screens/listening_rewind_view.dart';
import 'package:app_ui/src/widgets/generative_mix_cover.dart';
import 'package:app_ui/src/widgets/editorial_hero_carousel.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/listening_sparkline.dart';
import 'package:app_ui/src/widgets/reachability_pull_down.dart';
import 'package:app_ui/src/widgets/solid_play_icon.dart';
import 'package:app_ui/src/widgets/sonic_map.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/layout_editor_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/section_morph_route.dart';

/// Editorial & Bento Home Dashboard: time-aware greeting, stadium mood/filter
/// pills, Jump Back In bento grid, 4-row Quick Picks matrix, On Rotation album
/// carousel, and Sonic Mixes with custom-painted geometric covers.
class HomeView extends StatefulWidget {
  const HomeView({
    required this.controller,
    required this.onOpenAlbum,
    this.onOpenRadio,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks, [Rect? sourceRect])
  onOpenAlbum;
  final VoidCallback? onOpenRadio;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Morning Session';
    if (hour >= 12 && hour < 17) return 'Afternoon Session';
    if (hour >= 17 && hour < 22) return 'Evening Session';
    return 'Late Night Rotation';
  }

  List<Track> _applyShowFilter(List<Track> tracks, HomeShowFilter showFilter) {
    final disliked = widget.controller.dislikedTrackIds;
    final filtered = tracks
        .where((t) => !disliked.contains(t.id))
        .toList(growable: false);
    switch (showFilter) {
      case HomeShowFilter.all:
        return filtered;
      case HomeShowFilter.lossless:
        return filtered
            .where(
              (t) =>
                  t.format == 'flac' ||
                  t.format == 'alac' ||
                  t.format == 'wav' ||
                  t.format == 'aiff' ||
                  (t.sampleRate ?? 0) >= 88200,
            )
            .toList(growable: false);
      case HomeShowFilter.recent:
        return filtered.reversed.toList(growable: false);
      case HomeShowFilter.gems:
        final recentIds = widget.controller.recentlyPlayed
            .map((t) => t.id)
            .toSet();
        final gems = filtered
            .where((t) => !recentIds.contains(t.id))
            .toList(growable: false);
        return gems.isEmpty ? filtered.reversed.toList(growable: false) : gems;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final allTracks = widget.controller.libraryTracks;
        if (widget.controller.isLibraryLoading && allTracks.isEmpty) {
          return const HomeDashboardSkeleton();
        }
        final activeMood = widget.controller.homeMoodFilter;
        final activeShowFilter = widget.controller.homeShowFilter;
        final tracks = _applyShowFilter(allTracks, activeShowFilter);
        final recent = widget.controller.recentlyPlayed;
        final aiPicks = widget.controller.aiRecommendations;
        final suggested = widget.controller.suggestedTracks
            .where((t) => !widget.controller.dislikedTrackIds.contains(t.id))
            .toList(growable: false);
        final width = MediaQuery.sizeOf(context).width;
        final wide = width >= 840;
        final isSmallLibrary = allTracks.length < 20;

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

        final visibleSections =
            widget.controller.homeLayoutConfig.visibleHomeSections;

        final primaryContent = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                _header(
                  context,
                  allTracks.length,
                  albums.length,
                  artists.length,
                ),
                if (widget.controller.isOffline &&
                    widget.controller.hasOnlineSourcesEnabled) ...[
                  const SizedBox(height: 8),
                  FAlert(
                    key: const Key('offline_local_only_banner'),
                    icon: const Icon(FLucideIcons.wifiOff),
                    title: const Text('Offline. Showing local music.'),
                  ),
                ],
                if (widget.controller.showForYouMigrationNotice) ...[
                  const SizedBox(height: 12),
                  FAlert(
                    key: const Key('home_for_you_migration_notice'),
                    icon: const Icon(FLucideIcons.sparkles),
                    title: const Text(
                      "We've moved AI Picks to For You. Re-enable in layout settings if you want them on Home.",
                    ),
                    subtitle: Align(
                      alignment: Alignment.centerRight,
                      child: FButton(
                        key: const Key('dismiss_for_you_migration_btn'),
                        size: FButtonSizeVariant.xs,
                        variant: FButtonVariant.ghost,
                        mainAxisSize: MainAxisSize.min,
                        onPress: widget.controller.dismissForYouMigrationNotice,
                        child: const Text('Dismiss'),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (isSmallLibrary) ...[
                  _smallLibraryCard(context),
                ] else ...[
                  _moodPillStrip(context, activeMood),
                  const SizedBox(height: 10),
                  _showFilterStrip(context, activeShowFilter),
                  const SizedBox(height: 16),
                  for (final section in visibleSections)
                    ..._buildHomeSection(
                      context,
                      section.id,
                      allTracks: allTracks,
                      tracks: tracks,
                      albumEntries: albumEntries,
                      recent: recent,
                      aiPicks: aiPicks,
                      suggested: suggested,
                      activeMood: activeMood,
                      wide: wide,
                    ),
                  _rewindEntryCard(context),
                  if (widget.onOpenRadio != null ||
                      widget.controller.radioStations.isNotEmpty ||
                      allTracks.any((t) => t.isLiveStream)) ...[
                    const SizedBox(height: 16),
                    _liveRadioSection(context, allTracks),
                  ],
                ],
              ],
            ),
          ),
        );

        // One-handed reachability on compact viewports only; wide viewports
        // render the primary scrollable unwrapped.
        return wide
            ? primaryContent
            : ReachabilityPullDown(child: primaryContent);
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
    final current = widget.controller.currentTrack;
    final spotlight =
        current ??
        (widget.controller.libraryTracks.isNotEmpty
            ? widget.controller.libraryTracks.first
            : null);
    final isCurrent = spotlight != null && current?.id == spotlight.id;
    return GlassSurface(
      key: const Key('home_hero_banner'),
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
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
                  FButton(
                    key: const Key('home_for_you_btn'),
                    variant: FButtonVariant.secondary,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.sparkles, size: 16),
                    onPress: () {
                      widget.controller.logger.info(
                        'Navigation: opened For You',
                      );
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ForYouView(
                            controller: widget.controller,
                            onOpenAlbum: widget.onOpenAlbum,
                          ),
                        ),
                      );
                    },
                    child: const Text('For You'),
                  ),
                  FButton(
                    key: const Key('home_edit_layout_btn'),
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.grid, size: 16),
                    onPress: () => LayoutEditorSheet.show(
                      context: context,
                      controller: widget.controller,
                      screenId: 'home',
                      title: 'Edit Home Layout',
                    ),
                    child: const Text('Edit Layout'),
                  ),
                  if (spotlight != null)
                    FButton(
                      key: const Key('home_spotlight_play_btn'),
                      variant: FButtonVariant.secondary,
                      size: FButtonSizeVariant.sm,
                      mainAxisSize: MainAxisSize.min,
                      prefix: TrackArtwork(
                        uri: widget.controller.resolvedArtworkUri(spotlight),
                        thumbnailUri: widget.controller.resolvedThumbnailUri(
                          spotlight,
                        ),
                        size: 18,
                        borderRadius: 5,
                        icon: FLucideIcons.disc3,
                        colorSeed: spotlight.album ?? spotlight.artist,
                      ),
                      onPress: () {
                        if (isCurrent) {
                          widget.controller.togglePlay();
                        } else {
                          widget.controller.playTrack(spotlight);
                        }
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          '${isCurrent && widget.controller.isPlaying ? 'Pause' : (isCurrent ? 'Resume' : 'Play')} • ${MetadataCleaner.clean(spotlight.title)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Editorial entry card that pushes [ListeningRewindView].
  Widget _liveRadioSection(BuildContext context, List<Track> allTracks) {
    final colors = context.theme.colors;
    final seen = <String>{};
    final stations = <Track>[
      for (final t in allTracks)
        if (t.isLiveStream && seen.add('${t.sourceId}:${t.id}')) t,
      for (final t in widget.controller.radioStations)
        if (seen.add('${t.sourceId}:${t.id}')) t,
    ];
    return GlassSurface(
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(FLucideIcons.radio, size: 20, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Live Radio & Stations',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stations.isEmpty
                      ? 'Discover live streams or start an AI radio mix'
                      : '${stations.length} station${stations.length == 1 ? '' : 's'} ready to stream',
                  style: TextStyle(fontSize: 12, color: colors.mutedForeground),
                ),
              ],
            ),
          ),
          if (widget.onOpenRadio != null)
            FButton(
              key: const Key('home_browse_stations_btn'),
              size: FButtonSizeVariant.sm,
              variant: FButtonVariant.outline,
              onPress: widget.onOpenRadio,
              child: const Text('Browse Stations'),
            ),
        ],
      ),
    );
  }

  Widget _rewindEntryCard(BuildContext context) {
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    return GestureDetector(
      key: const Key('home_listening_rewind_entry'),
      onTap: () {
        widget.controller.logger.info('Home: opened Listening Rewind');
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ListeningRewindView(controller: widget.controller),
          ),
        );
      },
      child: GlassSurface(
        // blurSigma 0: no new BackdropFilter inside a scrollable.
        blurSigma: 0.0,
        borderRadius: BorderRadius.circular(18),
        accentBorderColor: accent,
        opacity: 0.8,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(FLucideIcons.history, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'LISTENING REWIND',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Your month in plays, hours & top artists',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              FLucideIcons.chevronRight,
              size: 16,
              color: colors.mutedForeground,
            ),
          ],
        ),
      ),
    );
  }

  Widget _smallLibraryCard(BuildContext context) {
    final colors = context.theme.colors;
    return GlassSurface(
      key: const Key('home_small_library_card'),
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(FLucideIcons.music, size: 20, color: colors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your library is small. Add more music, or open Sources to connect a server.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                ),
              ),
            ],
          ),
          if (widget.controller.canRescanLibrary) ...[
            const SizedBox(height: 12),
            FButton(
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: widget.controller.rescanLibrary,
              child: const Text('Rescan Library'),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildHomeSection(
    BuildContext context,
    String id, {
    required List<Track> allTracks,
    required List<Track> tracks,
    required List<MapEntry<String, List<Track>>> albumEntries,
    required List<Track> recent,
    required List<Track> aiPicks,
    required List<Track> suggested,
    required MoodFilter activeMood,
    required bool wide,
  }) {
    switch (id) {
      case 'pinned':
        if (wide || widget.controller.pinnedItems.isEmpty) return const [];
        return [
          _sectionLabel(context, 'PINNED'),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.controller.pinnedItems.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = widget.controller.pinnedItems[index];
                return FButton(
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.outline,
                  onPress: () => widget.controller.startRadio(),
                  child: Text(item),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
        ];
      case 'jump_back_in':
        if (albumEntries.isEmpty) return const [];
        return [
          _sectionLabel(
            context,
            'JUMP BACK IN',
            reason: HomeShelfReasons.jumpBackIn,
          ),
          const SizedBox(height: 10),
          _bentoGrid(context, albumEntries, wide: wide),
          const SizedBox(height: 22),
        ];
      case 'quick_picks':
        if (tracks.isEmpty) return const [];
        return [
          _sectionLabel(
            context,
            'QUICK PICKS',
            reason: HomeShelfReasons.quickPicks,
          ),
          const SizedBox(height: 10),
          _quickPicksMatrix(context, tracks),
          const SizedBox(height: 22),
        ];
      case 'on_rotation':
        if (albumEntries.isEmpty) return const [];
        return [
          _sectionLabel(context, 'YOUR ALBUMS'),
          const SizedBox(height: 10),
          _onRotationCarousel(context, albumEntries),
          const SizedBox(height: 22),
        ];
      case 'listening_pulse':
        return [
          _sectionLabel(context, 'LISTENING PULSE'),
          const SizedBox(height: 10),
          _listeningPulseCard(context, allTracks, recent, activeMood),
          const SizedBox(height: 22),
        ];
      case 'sonic_mixes':
        if (tracks.isEmpty) return const [];
        return [
          _sectionLabel(
            context,
            'SONIC MIXES',
            reason: HomeShelfReasons.sonicMixes,
          ),
          const SizedBox(height: 10),
          _sonicMixesShelf(context, tracks, recent),
          const SizedBox(height: 22),
        ];
      case 'ai_picks':
        if (aiPicks.isEmpty) return const [];
        return [
          _sectionLabel(context, 'AI PICKS FOR YOU'),
          const SizedBox(height: 10),
          _suggestedOnlineShelf(context, aiPicks),
          const SizedBox(height: 22),
        ];
      case 'auto_suggested_online':
        if (suggested.isEmpty) return const [];
        return [
          _sectionLabel(context, 'AUTO-SUGGESTED ONLINE'),
          const SizedBox(height: 10),
          _suggestedOnlineShelf(context, suggested),
          const SizedBox(height: 22),
        ];
      default:
        return const [];
    }
  }

  Widget _moodPillStrip(BuildContext context, MoodFilter activeMood) {
    final moods = MoodFilter.values
        .where((m) => m != MoodFilter.gems)
        .toList(growable: false);
    return Column(
      key: const Key('home_mood_row'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mood',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: context.theme.colors.mutedForeground,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            itemCount: moods.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final mood = moods[index];
              final selected = activeMood == mood;
              return Center(
                child: FButton(
                  key: Key('mood_pill_${mood.name}'),
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: selected
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: () => widget.controller.setHomeMoodFilter(mood),
                  child: Text(
                    mood.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _showFilterStrip(BuildContext context, HomeShowFilter activeFilter) {
    return Column(
      key: const Key('home_show_filter_row'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Show',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: context.theme.colors.mutedForeground,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            itemCount: HomeShowFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final filter = HomeShowFilter.values[index];
              final selected = activeFilter == filter;
              return Center(
                child: FButton(
                  key: Key('show_pill_${filter.name}'),
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: selected
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: () => widget.controller.setHomeShowFilter(filter),
                  child: Text(
                    filter.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _listeningPulseCard(
    BuildContext context,
    List<Track> allTracks,
    List<Track> recent,
    MoodFilter activeMood,
  ) {
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    final losslessCount = allTracks.where((t) {
      final fmt = t.format?.toUpperCase() ?? '';
      return fmt == 'FLAC' ||
          fmt == 'WAV' ||
          fmt == 'ALAC' ||
          (t.sampleRate ?? 0) > 44100;
    }).length;
    final base = math.max(12.0, recent.length * 6.0);
    final activity = <double>[
      base * 0.45,
      base * 0.72,
      base * 0.58,
      base * 0.90,
      base * 0.78,
      base * 1.15,
      base * 1.05,
    ];
    return GlassSurface(
      borderRadius: BorderRadius.circular(20),
      accentBorderColor: accent,
      opacity: 0.76,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(FLucideIcons.sparkles, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  activeMood == MoodFilter.all
                      ? '7-Day Taste Pulse'
                      : '${activeMood.label} Resonance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListeningSparkline(values: activity, accentColor: accent, height: 78),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$losslessCount Lossless • ${recent.length} Recent Plays',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.mutedForeground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              FButton(
                key: const Key('open_sonic_map_button'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                prefix: const Icon(FLucideIcons.compass, size: 13),
                onPress: () async {
                  final embeddings =
                      await widget.controller.embeddingRepository
                          ?.allEmbeddings() ??
                      const <String, List<double>>{};
                  if (!context.mounted) return;
                  await showFSheet<void>(
                    context: context,
                    side: FLayout.btt,
                    builder: (sheetCtx) => Container(
                      height: MediaQuery.sizeOf(context).height * 0.72,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  '2D Sonic Map',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                FButton.icon(
                                  variant: FButtonVariant.ghost,
                                  size: FButtonSizeVariant.xs,
                                  onPress: () => Navigator.of(sheetCtx).pop(),
                                  child: const Icon(FLucideIcons.x, size: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: SonicMapSheet(
                                tracks: allTracks,
                                embeddings: embeddings,
                                accentColor: accent,
                                onPlaySelection: (selected) {
                                  Navigator.of(sheetCtx).pop();
                                  widget.controller.playTracks(selected);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Sonic Map'),
              ),
            ],
          ),
        ],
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
                onTap: () {
                  widget.controller.logger.info(
                    'Home: opened album "${entry.key}"',
                  );
                  widget.onOpenAlbum(
                    entry.key,
                    entry.value,
                    captureSourceRect(context),
                  );
                },
                child: SizedBox(
                  width: tileWidth,
                  height: 58,
                  child: GlassSurface(
                    borderRadius: BorderRadius.circular(14),
                    blurSigma: 0.0,
                    child: Row(
                      children: [
                        TrackArtwork(
                          uri: widget.controller.resolvedArtworkUri(
                            entry.value.first,
                          ),
                          thumbnailUri: widget.controller.resolvedThumbnailUri(
                            entry.value.first,
                          ),
                          size: 58,
                          borderRadius: 12,
                          colorSeed: entry.key,
                          heroTag:
                              'home_art_${entry.value.first.sourceId}_${entry.value.first.id}',
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              MetadataCleaner.clean(entry.key),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: SolidPlayIcon(
                            size: 16,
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
            itemBuilder: (context, i) => GestureDetector(
              onLongPress: () => showTrackActionSheet(
                context,
                controller: widget.controller,
                track: slice[i],
                onOpenAlbum: widget.onOpenAlbum,
              ),
              child: FTile(
                prefix: TrackArtwork(
                  uri: widget.controller.resolvedArtworkUri(slice[i]),
                  thumbnailUri: widget.controller.resolvedThumbnailUri(
                    slice[i],
                  ),
                  size: 42,
                  borderRadius: 10,
                  colorSeed: slice[i].album ?? slice[i].artist,
                ),
                title: Text(
                  MetadataCleaner.clean(slice[i].title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  MetadataCleaner.clean(slice[i].artist),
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
    final items = albums
        .map((entry) {
          final track = entry.value.first;
          return EditorialHeroItem(
            id: track.id,
            sourceId: track.sourceId,
            title: entry.key,
            subtitle: '${entry.value.length} tracks',
            metaBadge: _albumMetaBadge(entry.value),
            artworkUri: widget.controller.resolvedArtworkUri(track),
            thumbnailUri: widget.controller.resolvedThumbnailUri(track),
            isActive: widget.controller.currentTrack?.id == track.id,
          );
        })
        .toList(growable: false);

    return SizedBox(
      height: 244,
      child: EditorialHeroCarousel(
        items: items,
        onOpenItem: (item) {
          final entry = albums.firstWhere(
            (e) =>
                e.value.first.id == item.id &&
                e.value.first.sourceId == item.sourceId,
          );
          widget.controller.logger.info('Home: opened album "${entry.key}"');
          widget.onOpenAlbum(
            entry.key,
            entry.value,
            captureSourceRect(context),
          );
        },
        onPlayItem: (item) {
          final entry = albums.firstWhere(
            (e) =>
                e.value.first.id == item.id &&
                e.value.first.sourceId == item.sourceId,
          );
          widget.controller.playTracks(entry.value, startIndex: 0);
        },
      ),
    );
  }

  String _albumMetaBadge(List<Track> tracks) {
    final lossless = tracks.any((t) {
      final fmt = t.format?.toUpperCase() ?? '';
      return fmt == 'FLAC' || fmt == 'WAV' || fmt == 'ALAC';
    });
    return lossless ? 'Lossless' : '${tracks.length} tracks';
  }

  Widget _sonicMixesShelf(
    BuildContext context,
    List<Track> tracks,
    List<Track> recent,
  ) {
    final colors = context.theme.colors;
    final mixes =
        <({String title, String subtitle, List<Track> items, Color color})>[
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
      height: 192,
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
                      thumbnailUri: widget.controller.resolvedThumbnailUri(
                        track,
                      ),
                      size: 112,
                      borderRadius: 12,
                      colorSeed: track.title,
                      heroTag: 'home_art_${track.sourceId}_${track.id}',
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

  Widget _sectionLabel(BuildContext context, String title, {String? reason}) {
    final colors = context.theme.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: colors.mutedForeground,
          ),
        ),
        if (reason != null) ...[
          const SizedBox(height: 2),
          Text(
            reason,
            style: TextStyle(
              fontSize: 12,
              color: colors.mutedForeground.withValues(alpha: 0.8),
            ),
          ),
        ],
      ],
    );
  }
}
