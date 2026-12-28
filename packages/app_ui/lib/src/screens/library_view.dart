import 'dart:async';
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart'
    show AlertDialog, MaterialPageRoute, showDialog;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/screens/playlist_view.dart';
import 'package:app_ui/src/widgets/alphabet_scrub_rail.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/reachability_pull_down.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:app_ui/src/widgets/section_morph_route.dart';
import 'package:app_ui/src/window_size_class.dart';

enum _LibraryTab { tracks, albums, artists, playlists, folders }

class LibraryView extends StatefulWidget {
  const LibraryView({
    required this.controller,
    this.onOpenAlbum,
    this.onPickFolders,
    this.onOpenSources,
    super.key,
  });

  final PlayerController controller;
  final void Function(
    String albumTitle,
    List<Track> tracks, [
    Rect? sourceRect,
  ])?
  onOpenAlbum;
  final VoidCallback? onPickFolders;
  final VoidCallback? onOpenSources;

  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  _LibraryTab _tab = _LibraryTab.tracks;
  final List<String> _folderSegments = <String>[];
  final ScrollController _tracksScrollController = ScrollController();
  final GlobalKey _scrollViewKey = GlobalKey();
  final GlobalKey _tracksAnchorKey = GlobalKey();
  final Map<String, GlobalKey> _sectionKeys = <String, GlobalKey>{};
  String? _activeSectionLabel;
  bool _compactRows = false;
  bool _offlineOnly = false;
  String? _selectedArtistFilter;

  String _sectionLabelForTrack(Track track) {
    final mode = widget.controller.librarySortMode;
    if (mode == LibrarySortMode.year) {
      final y = track.year ?? 0;
      if (y >= 2020) return '20s';
      if (y >= 2010) return '10s';
      if (y >= 2000) return '00s';
      if (y >= 1990) return '90s';
      if (y >= 1980) return '80s';
      return '70s';
    }
    final raw = switch (mode) {
      LibrarySortMode.artist => MultiArtistParser.normalizeDisplay(
        MetadataCleaner.clean(track.artist),
      ),
      LibrarySortMode.album => MetadataCleaner.clean(track.album ?? ''),
      LibrarySortMode.title ||
      LibrarySortMode.recentlyAdded => MetadataCleaner.clean(track.title),
      LibrarySortMode.year => '',
    };
    return computeTrackSortKey(raw);
  }

  String _compactQualityTag(Track track) {
    final fmt = track.format?.trim().toUpperCase();
    if (fmt == null || fmt.isEmpty) return '';
    if (track.sampleRate != null && track.sampleRate! > 48000) {
      final khz = (track.sampleRate! / 1000).toStringAsFixed(
        track.sampleRate! % 1000 == 0 ? 0 : 1,
      );
      return '$fmt ${khz}kHz';
    }
    if (track.bitrate != null && track.bitrate! > 0) {
      return '$fmt ${track.bitrate}k';
    }
    return fmt;
  }

  double _tracksStartOffset() {
    final rootCtx = _scrollViewKey.currentContext;
    final anchorCtx = _tracksAnchorKey.currentContext;
    if (rootCtx == null || anchorCtx == null) return 0.0;
    final rootBox = rootCtx.findRenderObject();
    final anchorBox = anchorCtx.findRenderObject();
    if (rootBox is! RenderBox || anchorBox is! RenderBox) return 0.0;
    final dy = anchorBox.localToGlobal(Offset.zero, ancestor: rootBox).dy;
    return (_tracksScrollController.offset + dy).clamp(0.0, double.infinity);
  }

  @override
  void dispose() {
    _tracksScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => _buildContent(context),
    );
  }

  /// Wraps [child] in [ReachabilityPullDown] on compact viewports only, so the
  /// header controls and filter pills can be pulled into one-handed thumb
  /// range. Wide viewports render [child] unwrapped.
  Widget _pullDownIfNeeded(BuildContext context, Widget child) {
    final size = MediaQuery.sizeOf(context);
    final isCompactLandscape =
        consoleLayoutClassFor(size) == ConsoleLayoutClass.compactLandscape;
    return !isCompactLandscape && size.width < 840
        ? ReachabilityPullDown(child: child)
        : child;
  }

  Widget _buildContent(BuildContext context) {
    final tracks = widget.controller.sortedLibraryTracks;
    final colors = context.theme.colors;
    final playlists = widget.controller.playlists;

    if (widget.controller.isLibraryLoading && tracks.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1600),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ScanProgressRing(),
                const SizedBox(height: 16),
                Text(
                  'Scanning your library…',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 24),
                // Albums-grid placeholder so the tab content keeps a stable
                // geometry while the initial scan is in progress. Clipped to
                // a fixed budget so the loading column never overflows on
                // short viewports.
                SizedBox(
                  height: 190,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: 1.0,
                      child: const AlbumGridSkeleton(itemCount: 6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (tracks.isEmpty &&
        !widget.controller.hasLibraryFilters &&
        _selectedArtistFilter == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FCard(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    FLucideIcons.disc3,
                    size: 48,
                    color: colors.mutedForeground,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No music in your library yet',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Scan your device storage to import local FLAC, MP3, and WAV files.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.mutedForeground,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FButton(
                        key: const Key('library_empty_scan_btn'),
                        mainAxisSize: MainAxisSize.min,
                        prefix: const Icon(FLucideIcons.refreshCw, size: 16),
                        onPress: widget.controller.rescanLibrary,
                        child: const Text('Scan for music'),
                      ),
                      if (widget.onPickFolders != null)
                        FButton(
                          key: const Key('library_empty_folders_btn'),
                          variant: FButtonVariant.outline,
                          mainAxisSize: MainAxisSize.min,
                          prefix: const Icon(FLucideIcons.folderPlus, size: 16),
                          onPress: widget.onPickFolders,
                          child: const Text('Choose Music Folders'),
                        ),
                      if (widget.onOpenSources != null)
                        FButton(
                          key: const Key('library_empty_sources_btn'),
                          variant: FButtonVariant.outline,
                          mainAxisSize: MainAxisSize.min,
                          prefix: const Icon(FLucideIcons.blocks, size: 16),
                          onPress: widget.onOpenSources,
                          child: const Text('Open Sources'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final recent = widget.controller.recentlyPlayed;
    final mostPlayed = widget.controller.mostPlayedTracks;
    final artistByCanonical = <String, String>{};
    for (final t in tracks) {
      for (final a in MultiArtistParser.parse(
        MetadataCleaner.clean(t.artist),
      )) {
        final key = MultiArtistParser.canonicalKey(a);
        if (key.isNotEmpty) {
          artistByCanonical.putIfAbsent(key, () => a);
        }
      }
    }
    final distinctArtists = artistByCanonical.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final selectedKey = _selectedArtistFilter == null
        ? null
        : MultiArtistParser.canonicalKey(_selectedArtistFilter!);
    final artistFiltered = selectedKey == null
        ? tracks
        : tracks
              .where(
                (t) => MultiArtistParser.parse(
                  MetadataCleaner.clean(t.artist),
                ).any((a) => MultiArtistParser.canonicalKey(a) == selectedKey),
              )
              .toList(growable: false);
    final filteredTracks = _offlineOnly
        ? artistFiltered
              .where((t) => t.sourceId == 'local')
              .toList(growable: false)
        : artistFiltered;

    final showSectionHeaders =
        widget.controller.librarySortMode != LibrarySortMode.recentlyAdded;
    final presentSections = <String>[];
    final seenSections = <String>{};
    for (final t in filteredTracks) {
      final s = _sectionLabelForTrack(t);
      if (seenSections.add(s)) {
        presentSections.add(s);
        _sectionKeys.putIfAbsent(s, () => GlobalKey());
      }
    }
    final isYearSort =
        widget.controller.librarySortMode == LibrarySortMode.year;
    final railLabels = isYearSort
        ? const ['20s', '10s', '00s', '90s', '80s', '70s']
        : (presentSections.length >= 2
              ? presentSections
              : const ['A', 'D', 'G', 'J', 'M', 'P', 'S', 'V', 'Z']);

    void jumpToLabel(String label) {
      if (!_tracksScrollController.hasClients || filteredTracks.isEmpty) return;
      setState(() => _activeSectionLabel = label);
      final idx = filteredTracks.indexWhere((t) {
        if (isYearSort) {
          return _sectionLabelForTrack(t) == label;
        }
        final sec = _sectionLabelForTrack(t);
        if (label == '#') return sec == '#';
        return sec != '#' && sec.codeUnitAt(0) >= label.codeUnitAt(0);
      });
      final targetSection = idx >= 0
          ? _sectionLabelForTrack(filteredTracks[idx])
          : (presentSections.isNotEmpty ? presentSections.last : null);
      final sectionCtx = targetSection != null
          ? _sectionKeys[targetSection]?.currentContext
          : null;
      if (sectionCtx != null) {
        unawaited(
          Scrollable.ensureVisible(
            sectionCtx,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: 0.02,
          ),
        );
        return;
      }
      final maxExtent = _tracksScrollController.position.maxScrollExtent;
      if (idx < 0) {
        unawaited(
          _tracksScrollController.animateTo(
            maxExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          ),
        );
        return;
      }
      final rowExtent = _compactRows ? 44.0 : 82.0;
      final sectionsBefore = presentSections.indexOf(targetSection ?? '');
      final sectionHeaderExtra = showSectionHeaders && sectionsBefore > 0
          ? sectionsBefore * 28.0
          : 0.0;
      final headerOffset = _tracksStartOffset();
      unawaited(
        _tracksScrollController.animateTo(
          (headerOffset + idx * rowExtent + sectionHeaderExtra).clamp(
            0.0,
            maxExtent,
          ),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        ),
      );
    }

    final scaffold = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1020),
        child: Stack(
          children: [
            CustomScrollView(
              key: _scrollViewKey,
              controller: _tracksScrollController,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _headerControls(context, tracks.length),
                        if (widget.controller.isOffline &&
                            widget.controller.hasOnlineSourcesEnabled) ...[
                          const SizedBox(height: 8),
                          FAlert(
                            key: const Key('offline_local_only_banner'),
                            icon: const Icon(FLucideIcons.wifiOff),
                            title: const Text('Offline. Showing local music.'),
                          ),
                        ],
                        const SizedBox(height: 10),
                        _modeAndSortBar(context),
                        _activeFilterChips(context),
                        if (recent.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _horizontalTrackShelf(
                            context,
                            title: 'Recently Played',
                            tracks: recent,
                          ),
                        ],
                        if (mostPlayed.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _horizontalTrackShelf(
                            context,
                            title: 'Most Played',
                            tracks: mostPlayed,
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                ...switch (_tab) {
                  _LibraryTab.tracks =>
                    filteredTracks.isEmpty
                        ? [SliverToBoxAdapter(child: _filterEmptyState(colors))]
                        : _tracksSlivers(
                            context,
                            filteredTracks,
                            distinctArtists: distinctArtists,
                          ),
                  _LibraryTab.albums => _albumsSlivers(context, tracks),
                  _LibraryTab.artists => _artistsSlivers(context, tracks),
                  _LibraryTab.playlists =>
                    playlists.isEmpty
                        ? [
                            SliverToBoxAdapter(
                              child: _playlistsEmptyState(colors),
                            ),
                          ]
                        : [
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              sliver: SliverList.separated(
                                itemCount: playlists.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final playlist = playlists[index];
                                  return FTile(
                                    title: Text(
                                      playlist.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${playlist.length} ${playlist.length == 1 ? 'track' : 'tracks'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.mutedForeground,
                                        fontSize: 12,
                                      ),
                                    ),
                                    prefix: TrackArtwork(
                                      uri: playlist.tracks.isNotEmpty
                                          ? widget.controller
                                                .resolvedArtworkUri(
                                                  playlist.tracks.first,
                                                )
                                          : null,
                                      thumbnailUri: playlist.tracks.isNotEmpty
                                          ? widget.controller
                                                .resolvedThumbnailUri(
                                                  playlist.tracks.first,
                                                )
                                          : null,
                                      size: 42,
                                      borderRadius: 8,
                                    ),
                                    onPress: playlist.tracks.isNotEmpty
                                        ? () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PlaylistView(
                                                controller: widget.controller,
                                                playlistId: playlist.id,
                                              ),
                                            ),
                                          )
                                        : null,
                                  );
                                },
                              ),
                            ),
                          ],
                  _LibraryTab.folders => [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverMainAxisGroup(
                        slivers: _foldersBrowser(context, tracks),
                      ),
                    ),
                  ],
                },
                const SliverToBoxAdapter(child: SizedBox(height: 112)),
              ],
            ),
            if (_tab == _LibraryTab.tracks && filteredTracks.length > 1)
              Positioned(
                top: 12,
                bottom: 96,
                right: 4,
                child: AlphabetScrubRail(
                  labels: railLabels,
                  currentSection:
                      _activeSectionLabel ??
                      (presentSections.isNotEmpty
                          ? presentSections.first
                          : null),
                  onSelectLabel: jumpToLabel,
                ),
              ),
          ],
        ),
      ),
    );

    // One-handed reachability on compact viewports only; wide viewports
    // render the primary scrollable unwrapped. The section scrub rail rides
    // along so it stays within thumb reach while pulling.
    return _pullDownIfNeeded(context, scaffold);
  }

  Widget _headerControls(BuildContext context, int count) {
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    final losslessCount = widget.controller.libraryTracks.where((t) {
      final fmt = t.format?.toUpperCase() ?? '';
      return fmt == 'FLAC' ||
          fmt == 'WAV' ||
          fmt == 'ALAC' ||
          (t.sampleRate ?? 0) > 44100;
    }).length;
    return GlassSurface(
      key: const Key('library_hero_banner'),
      borderRadius: BorderRadius.circular(18),
      accentBorderColor: accent,
      opacity: 0.72,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '$count tracks',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.foreground,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              if (losslessCount > 0)
                FBadge(
                  variant: FBadgeVariant.secondary,
                  child: Text('$losslessCount Lossless'),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.controller.canRescanLibrary)
                FButton(
                  key: const Key('library_refresh_btn'),
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: const Icon(FLucideIcons.refreshCw, size: 15),
                  onPress: widget.controller.isLibraryLoading
                      ? null
                      : widget.controller.rescanLibrary,
                  child: Text(
                    widget.controller.isLibraryLoading
                        ? 'Refreshing…'
                        : 'Refresh',
                  ),
                ),
              if (widget.onPickFolders != null)
                FButton(
                  key: const Key('library_folders_btn'),
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: const Icon(FLucideIcons.folderSearch, size: 15),
                  onPress: widget.onPickFolders,
                  child: const Text('Folders'),
                ),
              if (widget.controller.onFetchMissingLyrics != null)
                FButton(
                  key: const Key('library_fetch_missing_lyrics_btn'),
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  prefix: const Icon(FLucideIcons.globe, size: 15),
                  onPress: widget.controller.isBackfillingLyrics
                      ? null
                      : widget.controller.fetchMissingLyricsOnline,
                  child: Text(
                    widget.controller.isBackfillingLyrics
                        ? 'Lyrics ${widget.controller.lyricsBackfillProgress?.done ?? 0}/${widget.controller.lyricsBackfillProgress?.total ?? 0}'
                        : 'Fetch Missing Lyrics',
                  ),
                ),
              FButton(
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.play, size: 16),
                onPress: () => widget.controller.playAll(shuffle: false),
                child: const Text('Play all'),
              ),
              FButton(
                key: const Key('library_radio_button'),
                variant: FButtonVariant.outline,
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
              FButton.icon(
                key: const Key('library_density_toggle'),
                variant: _compactRows
                    ? FButtonVariant.primary
                    : FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                onPress: () {
                  HapticFeedback.selectionClick();
                  widget.controller.logger.info(
                    'Library: row density -> ${_compactRows ? 'expanded' : 'compact'}',
                  );
                  setState(() => _compactRows = !_compactRows);
                },
                child: Icon(
                  _compactRows ? FLucideIcons.list : FLucideIcons.layoutList,
                  size: 16,
                ),
              ),
              FButton(
                key: const Key('library_filter_button'),
                variant: widget.controller.hasLibraryFilters
                    ? FButtonVariant.primary
                    : FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.sliders, size: 16),
                onPress: () => _showFilterSheet(context),
                child: Text(
                  widget.controller.hasLibraryFilters ? 'Filters' : 'Filter',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeAndSortBar(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Wrap(
          spacing: 6,
          children: [
            _tabChip('Tracks', _LibraryTab.tracks),
            _tabChip('Albums', _LibraryTab.albums),
            _tabChip('Artists', _LibraryTab.artists),
            _tabChip('Folders', _LibraryTab.folders),
            _tabChip('Playlists', _LibraryTab.playlists),
            FButton(
              key: const Key('library_offline_filter_pill'),
              size: FButtonSizeVariant.xs,
              mainAxisSize: MainAxisSize.min,
              variant: _offlineOnly
                  ? FButtonVariant.primary
                  : FButtonVariant.outline,
              prefix: Icon(
                _offlineOnly ? FLucideIcons.circleCheck : FLucideIcons.wifiOff,
                size: 12,
              ),
              onPress: () => setState(() => _offlineOnly = !_offlineOnly),
              child: const Text('Offline Ready'),
            ),
          ],
        ),
        Wrap(
          spacing: 4,
          children: [
            if (widget.controller.hasPlaylists || _tab == _LibraryTab.playlists)
              FButton.icon(
                size: FButtonSizeVariant.xs,
                variant: FButtonVariant.outline,
                onPress: () async {
                  final name = await _showNewPlaylistDialog(context);
                  if (name != null && name.isNotEmpty) {
                    await widget.controller.createPlaylist(name);
                  }
                },
                child: const Text('New Playlist'),
              ),
            for (final mode in LibrarySortMode.values)
              FButton(
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: widget.controller.librarySortMode == mode
                    ? FButtonVariant.primary
                    : FButtonVariant.ghost,
                onPress: () => widget.controller.setLibrarySortMode(mode),
                child: Text(mode.label),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tabChip(String label, _LibraryTab tab) => FButton(
    size: FButtonSizeVariant.xs,
    mainAxisSize: MainAxisSize.min,
    variant: _tab == tab ? FButtonVariant.primary : FButtonVariant.outline,
    onPress: () {
      widget.controller.logger.info('Library: opened tab "$label"');
      setState(() => _tab = tab);
    },
    child: Text(label),
  );

  /// Bottom sheet for library filtering: source, format, quality, and
  /// completeness filters with clear/apply actions.
  Future<void> _showFilterSheet(BuildContext context) async {
    final controller = widget.controller;

    // Collect available sources and formats from the full library.
    final sources = <String>{};
    final formats = <String>{};
    for (final t in controller.libraryTracks) {
      sources.add(t.sourceId);
      if (t.format != null && t.format!.isNotEmpty) {
        formats.add(t.format!.toUpperCase());
      }
    }
    final sortedSources = sources.toList()..sort();
    final sortedFormats = formats.toList()..sort();

    final currentSource = controller.librarySourceFilter;
    final currentFormats = Set<String>.of(controller.libraryFormatFilters);
    var losslessOnly = controller.libraryLosslessOnly;
    var albumCompleteOnly = controller.libraryAlbumCompleteOnly;

    await showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.82,
      builder: (ctx) => GlassSurface(
        key: const Key('library_filter_sheet'),
        borderRadius: BorderRadius.circular(20),
        opacity: 0.9,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Filter Library',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.theme.colors.foreground,
                  ),
                ),
                const Spacer(),
                FButton(
                  key: const Key('library_filter_clear_btn'),
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.xs,
                  onPress: controller.hasLibraryFilters
                      ? () {
                          controller.clearLibraryFilters();
                          Navigator.pop(ctx);
                        }
                      : null,
                  child: const Text('Clear All'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Source filter
            Text(
              'Source',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.theme.colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChip(
                  key: const Key('library_filter_source_all'),
                  label: 'All',
                  selected: currentSource == null,
                  onSelect: () => controller.setLibrarySourceFilter(null),
                ),
                for (final source in sortedSources)
                  _FilterChip(
                    key: Key('library_filter_source_$source'),
                    label: source,
                    selected: currentSource == source,
                    onSelect: () => controller.setLibrarySourceFilter(source),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Format filter
            Text(
              'Format',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.theme.colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final format in sortedFormats)
                  _FilterChip(
                    key: Key('library_filter_format_$format'),
                    label: format,
                    selected: currentFormats.contains(format),
                    onSelect: () =>
                        controller.toggleLibraryFormatFilter(format),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Quality toggle
            ListenableBuilder(
              listenable: controller,
              builder: (_, child) => FTile(
                key: const Key('library_filter_lossless_tile'),
                title: const Text('Lossless only'),
                subtitle: const Text(
                  'FLAC, WAV, ALAC, and high sample-rate tracks',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                suffix: FSwitch(
                  key: const Key('library_filter_lossless_switch'),
                  value: losslessOnly,
                  onChange: (v) => setState(() => losslessOnly = v),
                ),
                onPress: () => setState(() => losslessOnly = !losslessOnly),
              ),
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: controller,
              builder: (_, child) => FTile(
                key: const Key('library_filter_album_complete_tile'),
                title: const Text('Album complete only'),
                subtitle: const Text(
                  'Tracks with track or disc numbers set',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                suffix: FSwitch(
                  key: const Key('library_filter_album_complete_switch'),
                  value: albumCompleteOnly,
                  onChange: (v) => setState(() => albumCompleteOnly = v),
                ),
                onPress: () =>
                    setState(() => albumCompleteOnly = !albumCompleteOnly),
              ),
            ),
            const SizedBox(height: 20),

            // Apply / cancel
            Row(
              children: [
                Expanded(
                  child: FButton(
                    key: const Key('library_filter_cancel_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.md,
                    onPress: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FButton(
                    key: const Key('library_filter_apply_btn'),
                    variant: FButtonVariant.primary,
                    size: FButtonSizeVariant.md,
                    onPress: () {
                      controller.setLibraryLosslessOnly(losslessOnly);
                      controller.setLibraryAlbumCompleteOnly(albumCompleteOnly);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _showNewPlaylistDialog(BuildContext context) async {
    final textController = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Playlist'),
        content: FTextField(
          control: FTextFieldControl.managed(controller: textController),
          autofocus: true,
          label: const Text('Playlist name'),
        ),
        actions: [
          FButton(
            variant: FButtonVariant.ghost,
            onPress: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FButton(
            onPress: () => Navigator.pop(context, textController.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Widget _horizontalTrackShelf(
    BuildContext context, {
    required String title,
    required List<Track> tracks,
  }) {
    final colors = context.theme.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: colors.mutedForeground,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: tracks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final track = tracks[index];
              return GestureDetector(
                onTap: () => widget.controller.playTrack(track),
                child: SizedBox(
                  width: 168,
                  child: FCard(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          TrackArtwork(
                            uri: widget.controller.resolvedArtworkUri(track),
                            thumbnailUri: widget.controller
                                .resolvedThumbnailUri(track),
                            size: 46,
                            borderRadius: 6,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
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
                        ],
                      ),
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

  List<Widget> _tracksSlivers(
    BuildContext context,
    List<Track> tracks, {
    List<String> distinctArtists = const [],
  }) {
    final currentId = widget.controller.currentTrack?.id;
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    final showFilter = distinctArtists.length > 1;
    final rightPad = tracks.length > 1 ? 36.0 : 16.0;

    return [
      if (showFilter)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, rightPad, 8),
          sliver: SliverToBoxAdapter(
            child: SizedBox(
              key: const Key('artist_filter_bar'),
              height: 32,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FButton(
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: _selectedArtistFilter == null
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      onPress: () =>
                          setState(() => _selectedArtistFilter = null),
                      child: const Text('All Artists'),
                    ),
                  ),
                  for (final artist in distinctArtists)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FButton(
                        key: Key('artist_filter_$artist'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: _selectedArtistFilter == artist
                            ? FButtonVariant.primary
                            : FButtonVariant.outline,
                        onPress: () {
                          widget.controller.logger.info(
                            'Library: artist filter -> $artist',
                          );
                          setState(() {
                            _selectedArtistFilter =
                                _selectedArtistFilter == artist ? null : artist;
                          });
                        },
                        child: Text(artist),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: KeyedSubtree(
          key: _tracksAnchorKey,
          child: const SizedBox.shrink(),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 0, rightPad, 100),
        sliver: SliverList.separated(
          itemCount: tracks.length,
          separatorBuilder: (_, _) => _compactRows
              ? const SizedBox(height: 4)
              : const SizedBox.shrink(),
          itemBuilder: (context, index) {
            final track = tracks[index];
            final isCurrent = track.id == currentId;
            final qualityTag = _compactQualityTag(track);
            final showSectionHeaders =
                widget.controller.librarySortMode !=
                LibrarySortMode.recentlyAdded;
            final section = _sectionLabelForTrack(track);
            final isFirstInSection =
                showSectionHeaders &&
                (index == 0 ||
                    _sectionLabelForTrack(tracks[index - 1]) != section);
            Widget wrapSection(Widget row) {
              if (!isFirstInSection) return row;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    key: _sectionKeys[section],
                    padding: EdgeInsets.fromLTRB(4, index == 0 ? 2 : 10, 4, 6),
                    child: Row(
                      key: Key('library_section_$section'),
                      children: [
                        Text(
                          section,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 1,
                            color: colors.border.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  row,
                ],
              );
            }

            if (_compactRows) {
              final mins = track.duration.inMinutes;
              final secs = (track.duration.inSeconds % 60).toString().padLeft(
                2,
                '0',
              );
              return wrapSection(
                RepaintBoundary(
                  child: GestureDetector(
                    onTap: () => widget.controller.playTrack(track),
                    onLongPress: () => showTrackActionSheet(
                      context,
                      controller: widget.controller,
                      track: track,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    child: Container(
                      key: Key('compact_track_row_${track.id}'),
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? accent.withValues(alpha: 0.14)
                            : colors.secondary.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isCurrent
                              ? accent.withValues(alpha: 0.45)
                              : colors.border.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: isCurrent
                                    ? accent
                                    : colors.mutedForeground,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              MetadataCleaner.clean(track.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isCurrent ? accent : colors.foreground,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: Text(
                              MultiArtistParser.normalizeDisplay(
                                MetadataCleaner.clean(track.artist),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (qualityTag.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                qualityTag,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: colors.mutedForeground,
                                ),
                              ),
                            ),
                          Text(
                            '$mins:$secs',
                            style: TextStyle(
                              fontSize: 11,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: colors.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            final artistLabel = MultiArtistParser.normalizeDisplay(
              MetadataCleaner.clean(track.artist),
            );
            final albumLabel =
                track.album != null && track.album!.trim().isNotEmpty
                ? MetadataCleaner.clean(track.album!)
                : null;
            final subtitleParts = <String>[
              artistLabel,
              ?albumLabel,
              if (qualityTag.isNotEmpty) qualityTag,
            ];
            final isCompactLandscape =
                consoleLayoutClassFor(MediaQuery.sizeOf(context)) ==
                ConsoleLayoutClass.compactLandscape;
            return wrapSection(
              RepaintBoundary(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: isCompactLandscape ? 58 : 64,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: isCompactLandscape ? 6 : 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.controller.playTracks(
                              tracks,
                              startIndex: index,
                            ),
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
                            child: Row(
                              children: [
                                TrackArtwork(
                                  uri: widget.controller.resolvedArtworkUri(
                                    track,
                                  ),
                                  thumbnailUri: widget.controller
                                      .resolvedThumbnailUri(track),
                                  size: isCompactLandscape ? 42 : 46,
                                  borderRadius: 8,
                                  icon: isCurrent
                                      ? FLucideIcons.volume2
                                      : FLucideIcons.music,
                                  active: isCurrent,
                                  colorSeed: track.album ?? track.artist,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        MetadataCleaner.clean(track.title),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: isCurrent
                                              ? accent
                                              : colors.foreground,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitleParts.join(' • '),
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
                              ],
                            ),
                          ),
                        ),
                        if (track.sourceId != 'local') ...[
                          const SizedBox(width: 6),
                          FBadge(
                            variant: FBadgeVariant.secondary,
                            child: Text(track.sourceId.toUpperCase()),
                          ),
                          if (!track.isLiveStream) ...[
                            const SizedBox(width: 4),
                            Builder(
                              builder: (context) {
                                final dlProg = widget.controller
                                    .downloadProgressFor(track.id);
                                final isDl = widget.controller
                                    .isTrackDownloaded(track.id);
                                if (dlProg != null) {
                                  return Text(
                                    '${(dlProg * 100).round()}%',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  );
                                }
                                return FButton.icon(
                                  key: Key('library_download_${track.id}'),
                                  variant: FButtonVariant.ghost,
                                  size: FButtonSizeVariant.xs,
                                  onPress: isDl
                                      ? null
                                      : () => unawaited(
                                          widget.controller.downloadTrack(
                                            track,
                                          ),
                                        ),
                                  child: Icon(
                                    isDl
                                        ? FLucideIcons.circleCheck
                                        : FLucideIcons.download,
                                    size: 15,
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                        if (isCurrent) ...[
                          const SizedBox(width: 6),
                          AudioEqualizerBars(
                            isPlaying: widget.controller.isPlaying,
                            color: accent,
                            size: 14,
                          ),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          _format(track.duration),
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.mutedForeground,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        FPopoverMenu(
                          menu: [
                            FItemGroup(
                              children: [
                                FItem(
                                  prefix: const Icon(
                                    FLucideIcons.listPlus,
                                    size: 15,
                                  ),
                                  title: const Text('Play next'),
                                  onPress: () =>
                                      widget.controller.playNext(track),
                                ),
                                FItem(
                                  prefix: const Icon(
                                    FLucideIcons.plus,
                                    size: 15,
                                  ),
                                  title: const Text('Add to queue'),
                                  onPress: () =>
                                      widget.controller.addToQueue(track),
                                ),
                                FItem(
                                  prefix: const Icon(
                                    FLucideIcons.radio,
                                    size: 15,
                                  ),
                                  title: const Text('Start radio'),
                                  onPress: () =>
                                      widget.controller.startRadio(seed: track),
                                ),
                                FItem(
                                  prefix: const Icon(
                                    FLucideIcons.sparkles,
                                    size: 15,
                                  ),
                                  title: const Text('More like this (AI)'),
                                  onPress: () => widget.controller
                                      .startSimilarRadio(track),
                                ),
                              ],
                            ),
                          ],
                          builder: (context, popoverController, _) => SizedBox(
                            width: 48,
                            height: 48,
                            child: FButton.icon(
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: popoverController.toggle,
                              child: const Icon(
                                FLucideIcons.ellipsisVertical,
                                size: 16,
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
          },
        ),
      ),
    ];
  }

  List<Widget> _albumsSlivers(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final grouped = <String, List<Track>>{};
    for (final track in tracks) {
      final key = (track.album?.trim().isNotEmpty ?? false)
          ? track.album!
          : 'Singles & Unknown Album';
      grouped.putIfAbsent(key, () => <Track>[]).add(track);
    }
    final entries = <MapEntry<String, List<Track>>>[
      if (widget.controller.likedTracks.isNotEmpty)
        MapEntry('Liked Songs', widget.controller.likedTracks),
      if (widget.controller.dislikedTracks.isNotEmpty)
        MapEntry('Disliked Tracks', widget.controller.dislikedTracks),
      ...grouped.entries.toList()
        ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase())),
    ];

    return [
      SliverLayoutBuilder(
        builder: (context, constraints) {
          final gridWidth = math.max(0.0, constraints.crossAxisExtent - 32);
          final columns = math.max(2, ((gridWidth + 12) / (168 + 12)).floor());
          return SliverPadding(
            key: const Key('albums_grid'),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final albumTitle = entries[index].key;
                final albumTracks = entries[index].value;
                final lead = albumTracks.first;
                return GestureDetector(
                  onTap: () {
                    if (widget.onOpenAlbum != null) {
                      widget.onOpenAlbum!(
                        albumTitle,
                        albumTracks,
                        captureSourceRect(context),
                      );
                    } else {
                      widget.controller.playTracks(albumTracks);
                    }
                  },
                  child: FCard(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Center(
                              child: TrackArtwork(
                                uri: widget.controller.resolvedArtworkUri(lead),
                                thumbnailUri: widget.controller
                                    .resolvedThumbnailUri(lead),
                                size: 132,
                                borderRadius: 10,
                                icon: FLucideIcons.disc3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            albumTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${MultiArtistParser.normalizeDisplay(MetadataCleaner.clean(lead.artist))} • ${albumTracks.length} ${albumTracks.length == 1 ? 'track' : 'tracks'}',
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
                );
              }, childCount: entries.length),
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _artistsSlivers(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final grouped = <String, ({String displayName, List<Track> tracks})>{};
    for (final track in tracks) {
      final parsed = MultiArtistParser.parse(
        MetadataCleaner.clean(track.artist),
      );
      final names = parsed.isEmpty
          ? [
              MultiArtistParser.normalizeDisplay(
                MetadataCleaner.clean(track.artist),
              ),
            ]
          : parsed;
      for (final name in names) {
        final key = MultiArtistParser.canonicalKey(name);
        if (key.isEmpty) continue;
        final existing = grouped[key];
        if (existing == null) {
          grouped[key] = (displayName: name, tracks: <Track>[track]);
        } else if (!existing.tracks.any((t) => t.id == track.id)) {
          existing.tracks.add(track);
        }
      }
    }
    final entries = grouped.values.toList()
      ..sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );

    return [
      SliverPadding(
        key: const Key('artists_list'),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final artist = entries[index].displayName;
            final artistTracks = entries[index].tracks;
            return FTileGroup(
              label: Row(
                children: [
                  Expanded(
                    child: Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FButton(
                    key: Key('open_artist_$artist'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.ghost,
                    onPress: () => Navigator.of(context).push(
                      PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => ArtistView(
                          artistName: artist,
                          tracks: artistTracks,
                          controller: widget.controller,
                          onOpenAlbum: widget.onOpenAlbum,
                        ),
                        transitionsBuilder: (_, animation, _, child) =>
                            FadeTransition(opacity: animation, child: child),
                      ),
                    ),
                    child: const Text('Stage →'),
                  ),
                  const SizedBox(width: 6),
                  FBadge(
                    variant: FBadgeVariant.secondary,
                    child: Text('${artistTracks.length}'),
                  ),
                ],
              ),
              children: [
                for (final (trackIndex, track) in artistTracks.indexed) ...[
                  FTile(
                    title: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: track.album != null
                        ? Text(
                            track.album!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        : null,
                    prefix: TrackArtwork(
                      uri: widget.controller.resolvedArtworkUri(track),
                      thumbnailUri: widget.controller.resolvedThumbnailUri(
                        track,
                      ),
                      size: 38,
                      borderRadius: 6,
                    ),
                    details: track.id == widget.controller.currentTrack?.id
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AudioEqualizerBars(
                                isPlaying: widget.controller.isPlaying,
                                color: widget.controller.activeAccentColor(
                                  colors.primary,
                                ),
                                size: 14,
                              ),
                              const SizedBox(width: 8),
                              Text(_format(track.duration)),
                            ],
                          )
                        : Text(_format(track.duration)),
                    onPress: () => widget.controller.playTracks(
                      artistTracks,
                      startIndex: trackIndex,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ];
  }

  void _clearAllLibraryFilters() {
    widget.controller.clearLibraryFilters();
    if (_selectedArtistFilter != null) {
      setState(() => _selectedArtistFilter = null);
    }
  }

  Widget _activeFilterChips(BuildContext context) {
    final formats = widget.controller.libraryFormatFilters.toList()..sort();
    final source = widget.controller.librarySourceFilter;
    final artist = _selectedArtistFilter;
    final chips = <Widget>[
      for (final fmt in formats)
        FButton(
          key: Key('chip_format_${fmt.toLowerCase()}'),
          size: FButtonSizeVariant.xs,
          variant: FButtonVariant.secondary,
          mainAxisSize: MainAxisSize.min,
          onPress: () => widget.controller.toggleLibraryFormatFilter(fmt),
          child: Text('${fmt.toUpperCase()} only ×'),
        ),
      if (source != null)
        FButton(
          key: const Key('chip_source_filter'),
          size: FButtonSizeVariant.xs,
          variant: FButtonVariant.secondary,
          mainAxisSize: MainAxisSize.min,
          onPress: () => widget.controller.setLibrarySourceFilter(null),
          child: Text('Source: ${source == 'local' ? 'Local' : source} ×'),
        ),
      if (artist != null)
        FButton(
          key: const Key('chip_artist_filter'),
          size: FButtonSizeVariant.xs,
          variant: FButtonVariant.secondary,
          mainAxisSize: MainAxisSize.min,
          onPress: () => setState(() => _selectedArtistFilter = null),
          child: Text('Artist: $artist ×'),
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('library_active_filter_chips'),
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ...chips,
          if (chips.length >= 2)
            FButton(
              key: const Key('chip_clear_all_filters'),
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.ghost,
              mainAxisSize: MainAxisSize.min,
              onPress: _clearAllLibraryFilters,
              child: const Text('Clear all'),
            ),
        ],
      ),
    );
  }

  Widget _filterEmptyState(FColors colors) {
    return Center(
      key: const Key('library_filter_empty_state'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FCard(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FLucideIcons.searchX,
                  size: 44,
                  color: colors.mutedForeground,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No tracks match these filters',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                FButton(
                  key: const Key('library_clear_filters_btn'),
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.primary,
                  onPress: _clearAllLibraryFilters,
                  child: const Text('Clear filters'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _playlistsEmptyState(FColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FCard(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FLucideIcons.listMusic,
                  size: 48,
                  color: colors.mutedForeground,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No playlists yet',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Create a playlist to organize your favorite tracks.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.mutedForeground, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _foldersBrowser(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final childFolders = <String>{};
    final currentTracks = <Track>[];
    final folderPlayQueue = <Track>[];

    for (final track in tracks) {
      final segs = track.uri?.pathSegments ?? const <String>[];
      final dirSegs = segs.length > 1
          ? segs.sublist(0, segs.length - 1)
          : const <String>[];
      if (dirSegs.length < _folderSegments.length) continue;
      var matchesPrefix = true;
      for (var i = 0; i < _folderSegments.length; i++) {
        if (dirSegs[i] != _folderSegments[i]) {
          matchesPrefix = false;
          break;
        }
      }
      if (!matchesPrefix) continue;
      folderPlayQueue.add(track);
      if (dirSegs.length == _folderSegments.length) {
        currentTracks.add(track);
      } else {
        childFolders.add(dirSegs[_folderSegments.length]);
      }
    }

    final sortedFolders = childFolders.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final allItems = <Object?>[];
    for (final folder in sortedFolders) {
      allItems.add(folder);
    }
    for (final track in currentTracks) {
      allItems.add(track);
    }

    return [
      SliverToBoxAdapter(
        child: Column(
          key: const Key('folders_browser'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FBreadcrumb(
                    children: [
                      FBreadcrumbItem(
                        current: _folderSegments.isEmpty,
                        onPress: () => setState(() => _folderSegments.clear()),
                        child: const Text('Library'),
                      ),
                      for (var i = 0; i < _folderSegments.length; i++)
                        FBreadcrumbItem(
                          current: i == _folderSegments.length - 1,
                          onPress: () => setState(
                            () => _folderSegments.removeRange(
                              i + 1,
                              _folderSegments.length,
                            ),
                          ),
                          child: Text(_folderSegments[i]),
                        ),
                    ],
                  ),
                ),
                if (folderPlayQueue.isNotEmpty)
                  FButton(
                    key: const Key('play_folder_button'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.play, size: 14),
                    onPress: () => widget.controller.playTracks(
                      folderPlayQueue,
                      startIndex: 0,
                    ),
                    child: const Text('Play Folder'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (allItems.isEmpty)
              Center(
                child: FAlert(
                  icon: const Icon(FLucideIcons.folder),
                  title: const Text('Empty folder'),
                  subtitle: const Text('No audio files under this path.'),
                ),
              ),
          ],
        ),
      ),
      if (allItems.isNotEmpty)
        SliverList.separated(
          itemCount: allItems.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (context, index) {
            final item = allItems[index];
            if (item is String) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: FTile(
                  prefix: Icon(FLucideIcons.folder, color: colors.primary),
                  title: Text(item),
                  suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                  onPress: () => setState(() => _folderSegments.add(item)),
                ),
              );
            }
            final track = item as Track;
            final trackIndex = index - sortedFolders.length;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: FTile(
                prefix: TrackArtwork(
                  uri: widget.controller.resolvedArtworkUri(track),
                  thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                  size: 40,
                  borderRadius: 6,
                ),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                details: Text(_format(track.duration)),
                onPress: () => widget.controller.playTracks(
                  currentTracks,
                  startIndex: trackIndex,
                ),
              ),
            );
          },
        ),
    ];
  }
}

String _format(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Animated scan ring for library indexing with haptic ticks per quarter turn.
class ScanProgressRing extends StatefulWidget {
  const ScanProgressRing({super.key});

  @override
  State<ScanProgressRing> createState() => _ScanProgressRingState();
}

class _ScanProgressRingState extends State<ScanProgressRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    _controller.addListener(_tickOnQuarter);
  }

  void _tickOnQuarter() {
    final value = _controller.value;
    final segment = (value * 4).floor();
    if (segment != _ticks && segment % 1 == 0) {
      _ticks = segment;
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return SizedBox.fromSize(
      size: const Size(56, 56),
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _ScanPainter(
                progress: _controller.value,
                accentColor: colors.primary,
                trackColor: colors.border.withValues(alpha: 0.35),
              ),
              size: const Size(56, 56),
            );
          },
        ),
      ),
    );
  }
}

class _ScanPainter extends CustomPainter {
  _ScanPainter({
    required this.progress,
    required this.accentColor,
    required this.trackColor,
  });

  final double progress;
  final Color accentColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    final sweep = progress * 2 * math.pi;
    final start = -math.pi / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep.clamp(0, 2 * math.pi),
      false,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ScanPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      accentColor != oldDelegate.accentColor ||
      trackColor != oldDelegate.trackColor;
}

/// Simple filter chip used in the library filter sheet.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return FButton(
      key: Key('filter_chip_$label'),
      size: FButtonSizeVariant.sm,
      mainAxisSize: MainAxisSize.min,
      variant: selected ? FButtonVariant.primary : FButtonVariant.outline,
      onPress: onSelect,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: selected ? colors.primaryForeground : colors.foreground,
        ),
      ),
    );
  }
}
