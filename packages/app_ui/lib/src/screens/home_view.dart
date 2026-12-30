import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:local_ai/local_ai.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/for_you_view.dart';
import 'package:app_ui/src/screens/history_view.dart';
import 'package:app_ui/src/screens/listening_rewind_view.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/reachability_pull_down.dart';
import 'package:app_ui/src/widgets/save_offline_button.dart';
import 'package:app_ui/src/widgets/section_morph_route.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/window_size_class.dart';

/// Calm, library-first home screen: recent activity, recent additions, and mixes.
class HomeView extends StatefulWidget {
  const HomeView({
    required this.controller,
    required this.onOpenAlbum,
    this.onOpenRadio,
    this.onOpenSettings,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks, [Rect? sourceRect])
  onOpenAlbum;
  final VoidCallback? onOpenRadio;
  final VoidCallback? onOpenSettings;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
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
        final forgotten = widget
            .controller
            .offlineDashboardShelves
            .forgottenFavorites
            .where((t) => !disliked.contains(t.id))
            .toList(growable: false);
        if (forgotten.isNotEmpty) return forgotten;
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
    return ValueListenableBuilder<int>(
      valueListenable: widget.controller.homeFeedListenable,
      builder: (context, _, _) {
        final allTracks = widget.controller.libraryTracks;
        if (widget.controller.isLibraryLoading && allTracks.isEmpty) {
          return const HomeDashboardSkeleton();
        }
        final activeMood = widget.controller.homeMoodFilter;
        final activeShowFilter = widget.controller.homeShowFilter;
        final tracks = _applyShowFilter(allTracks, activeShowFilter);
        final recent = widget.controller.recentlyPlayed
            .where((t) => !widget.controller.dislikedTrackIds.contains(t.id))
            .toList(growable: false);
        final aiPicks = widget.controller.aiRecommendations;
        final offlineShelves = widget.controller.offlineDashboardShelves;
        final quickPicks = offlineShelves.quickPicks
            .where((t) => !widget.controller.dislikedTrackIds.contains(t.id))
            .toList(growable: false);
        final todPicks = offlineShelves.timeOfDayPicks
            .where((t) => !widget.controller.dislikedTrackIds.contains(t.id))
            .toList(growable: false);
        final todTitle = switch (offlineShelves.dayPart) {
          DashboardDayPart.morning => 'Morning Rhythm',
          DashboardDayPart.afternoon => 'Afternoon Rhythm',
          DashboardDayPart.evening => 'Evening Rhythm',
          DashboardDayPart.lateNight => 'Late-Night Rhythm',
        };
        final suggested = widget.controller.suggestedTracks
            .where((t) => !widget.controller.dislikedTrackIds.contains(t.id))
            .toList(growable: false);
        final size = MediaQuery.sizeOf(context);
        final layoutClass = consoleLayoutClassFor(size);
        final isCompactLandscape =
            layoutClass == ConsoleLayoutClass.compactLandscape;
        final wide = !isCompactLandscape && size.width >= 840;
        final isSmallLibrary = allTracks.length < 20;

        final albums = <String, List<Track>>{};
        for (final t in tracks) {
          final albumName = (t.album?.trim().isNotEmpty ?? false)
              ? t.album!.trim()
              : 'Singles & Unknown Album';
          albums.putIfAbsent(albumName, () => <Track>[]).add(t);
        }
        final albumEntries = albums.entries.toList();

        final primaryContent = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                _header(
                  context,
                  trackCount: tracks.length,
                  albumCount: albumEntries.length,
                ),
                if (widget.controller.isOffline &&
                    widget.controller.hasOnlineSourcesEnabled) ...[
                  const SizedBox(height: 12),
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
                    title: const Text('AI picks are available in For You.'),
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
                const SizedBox(height: 20),
                if (isSmallLibrary) ...[
                  _smallLibraryCard(context),
                  const SizedBox(height: 20),
                ],
                if (tracks.isNotEmpty) ...[
                  _heroStage(
                    context,
                    featuredTrack:
                        widget.controller.currentTrack ??
                        (recent.isNotEmpty ? recent.first : tracks.first),
                    wide: wide || isCompactLandscape,
                  ),
                  const SizedBox(height: 20),
                  _sectionLabel(context, 'Recently Played'),
                  const SizedBox(height: 10),
                  _recentlyPlayedShelf(
                    context,
                    recent.isEmpty
                        ? tracks.take(4).toList()
                        : recent.take(4).toList(),
                    wide: wide || isCompactLandscape,
                  ),
                  if (quickPicks.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionLabel(context, 'Quick Picks'),
                    const SizedBox(height: 10),
                    _suggestedShelf(context, quickPicks.take(10).toList()),
                  ],
                  if (todPicks.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionLabel(context, todTitle),
                    const SizedBox(height: 10),
                    _suggestedShelf(context, todPicks.take(10).toList()),
                  ],
                  const SizedBox(height: 20),
                  _sectionLabel(context, 'Recently Added'),
                  const SizedBox(height: 10),
                  _recentlyAddedList(context, tracks.take(8).toList()),
                  const SizedBox(height: 20),
                  _sectionLabel(context, 'Mixes'),
                  const SizedBox(height: 10),
                  _moodRow(context, activeMood),
                  const SizedBox(height: 10),
                  _mixesRow(context, tracks, recent),
                  if (aiPicks.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionLabel(context, 'For You'),
                    const SizedBox(height: 10),
                    _suggestedShelf(context, aiPicks.take(10).toList()),
                  ],
                  if (suggested.isNotEmpty && !widget.controller.isOffline) ...[
                    const SizedBox(height: 20),
                    _sectionLabel(context, 'Suggested Online'),
                    const SizedBox(height: 10),
                    _suggestedShelf(context, suggested.take(10).toList()),
                  ],
                  if (widget.onOpenRadio != null ||
                      widget.controller.radioStations.isNotEmpty ||
                      allTracks.any((t) => t.isLiveStream)) ...[
                    const SizedBox(height: 20),
                    _liveRadioSection(context, allTracks),
                  ],
                  const SizedBox(height: 12),
                  _rewindEntryCard(context),
                  if (albumEntries.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionLabel(context, 'Albums'),
                    const SizedBox(height: 10),
                    _albumShelf(
                      context,
                      albumEntries.take(wide ? 10 : 8).toList(),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );

        return wide || isCompactLandscape
            ? primaryContent
            : ReachabilityPullDown(child: primaryContent);
      },
    );
  }

  Widget _header(
    BuildContext context, {
    required int trackCount,
    required int albumCount,
  }) {
    final colors = context.theme.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.controller.listenerName.isNotEmpty
                      ? "${widget.controller.listenerName}'s Listening Room"
                      : 'Listen',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: colors.foreground,
                  ),
                ),
                Text(
                  '$trackCount tracks · $albumCount albums',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.mutedForeground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          FButton.icon(
            key: const Key('home_offline_toggle'),
            variant: widget.controller.isOffline
                ? FButtonVariant.primary
                : FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: () =>
                widget.controller.setOffline(!widget.controller.isOffline),
            child: Icon(
              widget.controller.isOffline
                  ? FLucideIcons.wifiOff
                  : FLucideIcons.wifi,
              size: 18,
            ),
          ),
          FButton.icon(
            key: const Key('home_shuffle_all_btn'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: () => widget.controller.playAll(shuffle: true),
            child: const Icon(FLucideIcons.shuffle, size: 18),
          ),
          FButton.icon(
            key: const Key('home_rewind_btn'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: () {
              Navigator.push(
                context,
                StudioPageRoute<void>(
                  origin: StudioPageRoute.originFromContext(context),
                  builder: (_) =>
                      ListeningRewindView(controller: widget.controller),
                ),
              );
            },
            child: const Icon(FLucideIcons.chartColumn, size: 18),
          ),
          FButton.icon(
            key: const Key('home_history_btn'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: () {
              Navigator.push(
                context,
                StudioPageRoute<void>(
                  origin: StudioPageRoute.originFromContext(context),
                  builder: (_) => HistoryView(
                    controller: widget.controller,
                    onOpenAlbum: widget.onOpenAlbum,
                  ),
                ),
              );
            },
            child: const Icon(FLucideIcons.history, size: 18),
          ),
          FButton.icon(
            key: const Key('home_radio_btn'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: widget.onOpenRadio ?? () => widget.controller.startRadio(),
            child: const Icon(FLucideIcons.radio, size: 18),
          ),
          FButton.icon(
            key: const Key('home_for_you_btn'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.sm,
            onPress: () {
              Navigator.of(context).push(
                StudioPageRoute<void>(
                  origin: StudioPageRoute.originFromContext(context),
                  builder: (_) => ForYouView(
                    controller: widget.controller,
                    onOpenAlbum: widget.onOpenAlbum,
                  ),
                ),
              );
            },
            child: const Icon(FLucideIcons.sparkles, size: 18),
          ),
          if (widget.onOpenSettings != null)
            FButton.icon(
              key: const Key('home_settings_btn'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              onPress: widget.onOpenSettings,
              child: const Icon(FLucideIcons.settings, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _heroStage(
    BuildContext context, {
    required Track featuredTrack,
    required bool wide,
  }) {
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    final isCurrent = widget.controller.currentTrack?.id == featuredTrack.id;
    final isPlaying = isCurrent && widget.controller.isPlaying;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final cleanTitle = MetadataCleaner.clean(featuredTrack.title);
    final cleanArtist = MultiArtistParser.normalizeDisplay(
      MetadataCleaner.clean(featuredTrack.artist),
    );
    final artSize = wide ? 96.0 : 76.0;

    return AnimatedContainer(
      key: const Key('home_hero_stage'),
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.all(wide ? 18 : 14),
      decoration: BoxDecoration(
        color: colors.secondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPlaying ? accent.withValues(alpha: 0.55) : colors.border,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: accent.withValues(alpha: isPlaying ? 0.85 : 0.32),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: TrackArtwork(
                uri: widget.controller.resolvedArtworkUri(featuredTrack),
                thumbnailUri: widget.controller.resolvedThumbnailUri(
                  featuredTrack,
                ),
                size: artSize,
                borderRadius: artSize / 2,
                colorSeed: featuredTrack.album ?? featuredTrack.artist,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (isPlaying) ...[
                      AudioEqualizerBars(
                        isPlaying: true,
                        color: accent,
                        size: 13,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        isPlaying
                            ? 'On the platter now'
                            : 'Pick up where you left off',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isPlaying ? accent : colors.mutedForeground,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  cleanTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: wide ? 20 : 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  featuredTrack.album != null &&
                          featuredTrack.album!.trim().isNotEmpty
                      ? '$cleanArtist · ${featuredTrack.album!.trim()}'
                      : cleanArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: colors.mutedForeground),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        key: const Key('home_hero_play_btn'),
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.primary,
                        prefix: Icon(
                          isPlaying ? FLucideIcons.pause : FLucideIcons.play,
                          size: 14,
                        ),
                        onPress: () {
                          if (isCurrent) {
                            widget.controller.togglePlay();
                          } else {
                            widget.controller.playTrack(featuredTrack);
                          }
                        },
                        child: Text(isPlaying ? 'Pause' : 'Play'),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        prefix: const Icon(FLucideIcons.shuffle, size: 14),
                        onPress: () => widget.controller.playAll(shuffle: true),
                        child: const Text('Shuffle all'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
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
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: colors.foreground,
            letterSpacing: -0.2,
          ),
        ),
        if (reason != null) ...[
          const SizedBox(height: 2),
          Text(
            reason,
            style: TextStyle(fontSize: 12, color: colors.mutedForeground),
          ),
        ],
      ],
    );
  }

  Widget _recentlyPlayedShelf(
    BuildContext context,
    List<Track> tracks, {
    required bool wide,
  }) {
    final colors = context.theme.colors;
    if (tracks.isEmpty) {
      return Text(
        'Play something to see it here.',
        style: TextStyle(color: colors.mutedForeground),
      );
    }
    final items = tracks.take(4).toList(growable: false);
    final cols = wide ? 4 : 2;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += cols) {
      final rowItems = items.skip(i).take(cols).toList(growable: false);
      rows.add(
        Row(
          children: [
            for (var j = 0; j < cols; j++) ...[
              if (j > 0) const SizedBox(width: 10),
              Expanded(
                child: j < rowItems.length
                    ? _recentTile(context, rowItems[j])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
      if (i + cols < items.length) {
        rows.add(const SizedBox(height: 10));
      }
    }
    return Column(children: rows);
  }

  Widget _recentTile(BuildContext context, Track track) {
    final colors = context.theme.colors;
    final isCurrent = widget.controller.currentTrack?.id == track.id;
    return GestureDetector(
      onTap: () => widget.controller.playTrack(track),
      onLongPress: () => showTrackActionSheet(
        context,
        controller: widget.controller,
        track: track,
        onOpenAlbum: widget.onOpenAlbum,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: colors.secondary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isCurrent
                  ? colors.primary.withValues(alpha: 0.55)
                  : colors.border,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              TrackArtwork(
                uri: widget.controller.resolvedArtworkUri(track),
                thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                size: 46,
                borderRadius: 8,
                colorSeed: track.album ?? track.artist,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      MetadataCleaner.clean(track.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isCurrent ? colors.primary : colors.foreground,
                      ),
                    ),
                    Text(
                      MetadataCleaner.clean(track.artist),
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
              if (isCurrent) ...[
                const SizedBox(width: 4),
                AudioEqualizerBars(
                  isPlaying: widget.controller.isPlaying,
                  color: colors.primary,
                  size: 13,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _recentlyAddedList(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    if (tracks.isEmpty) return const SizedBox.shrink();
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemExtent: 64,
      itemCount: tracks.length,
      itemBuilder: (context, i) {
        final track = tracks[i];
        final artist = MetadataCleaner.clean(track.artist);
        final album = (track.album?.trim().isNotEmpty ?? false)
            ? MetadataCleaner.clean(track.album!)
            : null;
        final subtitle = album != null ? '$artist • $album' : artist;
        return RepaintBoundary(
          child: Padding(
            key: Key('home_recent_added_${track.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                TrackArtwork(
                  uri: widget.controller.resolvedArtworkUri(track),
                  thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                  size: 46,
                  borderRadius: 8,
                  colorSeed: track.album ?? track.artist,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.controller.playTrack(track),
                    onLongPress: () => showTrackActionSheet(
                      context,
                      controller: widget.controller,
                      track: track,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    onSecondaryTapUp: (_) => showTrackActionSheet(
                      context,
                      controller: widget.controller,
                      track: track,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          MetadataCleaner.clean(track.title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (track.sourceId != 'local' && !track.isLiveStream) ...[
                  TrackDownloadIconButton(
                    buttonKey: Key('home_download_${track.id}'),
                    controller: widget.controller,
                    track: track,
                  ),
                ],
                SizedBox(
                  width: 48,
                  height: 48,
                  child: FButton.icon(
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () => showTrackActionSheet(
                      context,
                      controller: widget.controller,
                      track: track,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    child: const Icon(FLucideIcons.ellipsis, size: 16),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _moodRow(BuildContext context, MoodFilter activeMood) {
    final moods = MoodFilter.values
        .where((m) => m != MoodFilter.gems)
        .toList(growable: false);
    return SizedBox(
      key: const Key('home_mood_row'),
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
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
              child: Text(mood.label),
            ),
          );
        },
      ),
    );
  }

  Widget _mixesRow(
    BuildContext context,
    List<Track> tracks,
    List<Track> recent,
  ) {
    final colors = context.theme.colors;
    final mixes = <({String title, String subtitle, List<Track> items})>[
      (title: 'All tracks', subtitle: 'Shuffle your library', items: tracks),
      (
        title: 'Recently played',
        subtitle: 'Back to what you heard',
        items: recent.isEmpty ? tracks : recent,
      ),
      (
        title: 'Focus',
        subtitle: 'Instrumental and steady',
        items: tracks
            .where(
              (t) =>
                  (t.genre ?? '').toLowerCase().contains('ambient') ||
                  (t.genre ?? '').toLowerCase().contains('classical'),
            )
            .toList(),
      ),
      (
        title: 'Energy',
        subtitle: 'Upbeat picks',
        items: tracks.reversed.toList(),
      ),
    ];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: mixes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final mix = mixes[index];
          final items = mix.items.isEmpty ? tracks : mix.items;
          return GestureDetector(
            onTap: () => widget.controller.playTracks(
              items.take(30).toList(),
              startIndex: 0,
            ),
            child: Container(
              width: 148,
              height: 96,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.secondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'MIX',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    mix.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${items.length} tracks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.mutedForeground,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _suggestedShelf(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    return SizedBox(
      height: 196,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tracks.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final track = tracks[index];
          return SizedBox(
            width: 136,
            child: GestureDetector(
              onTap: () => widget.controller.playTrack(track),
              onLongPress: () => showTrackActionSheet(
                context,
                controller: widget.controller,
                track: track,
                onOpenAlbum: widget.onOpenAlbum,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrackArtwork(
                    uri: widget.controller.resolvedArtworkUri(track),
                    thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                    size: 136,
                    borderRadius: 12,
                    colorSeed: track.album ?? track.artist,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    MetadataCleaner.clean(track.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    MetadataCleaner.clean(track.artist),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _albumShelf(
    BuildContext context,
    List<MapEntry<String, List<Track>>> albums,
  ) {
    final colors = context.theme.colors;
    return SizedBox(
      height: 196,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final entry = albums[index];
          final track = entry.value.first;
          return SizedBox(
            width: 136,
            child: GestureDetector(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrackArtwork(
                    uri: widget.controller.resolvedArtworkUri(track),
                    thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                    size: 136,
                    borderRadius: 12,
                    colorSeed: entry.key,
                    heroTag: 'album_art_${track.sourceId}_${track.id}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    MetadataCleaner.clean(entry.key),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.value.length} tracks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _smallLibraryCard(BuildContext context) {
    final colors = context.theme.colors;
    return GlassSurface(
      key: const Key('home_small_library_card'),
      borderRadius: BorderRadius.circular(12),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your library is small',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.foreground,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add more music or connect a source to get started.',
            style: TextStyle(fontSize: 13, color: colors.mutedForeground),
          ),
          if (widget.controller.canRescanLibrary) ...[
            const SizedBox(height: 12),
            FButton(
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: widget.controller.rescanLibrary,
              child: const Text('Scan library'),
            ),
          ],
        ],
      ),
    );
  }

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
      borderRadius: BorderRadius.circular(12),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(FLucideIcons.radio, size: 18, color: colors.mutedForeground),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Live radio',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stations.isEmpty
                      ? 'Discover stations or start a radio mix.'
                      : '${stations.length} stations available',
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
              child: const Text('Browse'),
            ),
        ],
      ),
    );
  }

  Widget _rewindEntryCard(BuildContext context) {
    final colors = context.theme.colors;
    return GestureDetector(
      key: const Key('home_listening_rewind_entry'),
      onTap: () {
        Navigator.push(
          context,
          StudioPageRoute<void>(
            origin: StudioPageRoute.originFromContext(context),
            builder: (_) => ListeningRewindView(controller: widget.controller),
          ),
        );
      },
      child: GlassSurface(
        borderRadius: BorderRadius.circular(12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(FLucideIcons.history, size: 18, color: colors.mutedForeground),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Listening rewind',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Plays, time, and top artists.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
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
}
