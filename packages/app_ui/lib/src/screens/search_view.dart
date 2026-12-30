import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

enum _SearchScope {
  all('All'),
  offline('Offline'),
  online('Online'),
  stations('Stations');

  const _SearchScope(this.label);

  final String label;
}

enum _SearchEntityFilter {
  all('Everything'),
  songs('Songs'),
  albums('Albums'),
  artists('Artists');

  const _SearchEntityFilter(this.label);

  final String label;
}

class SearchView extends StatefulWidget {
  const SearchView({required this.controller, this.onOpenAlbum, super.key});

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final TextEditingController _textController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.all;
  _SearchEntityFilter _entityFilter = _SearchEntityFilter.all;
  List<Track> _localResults = const [];
  List<Track> _onlineResults = const [];
  bool _isLoadingOnline = false;
  String? _onlineError;
  Timer? _onlineDebounce;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _localResults = _defaultOffline();
    _onlineResults = widget.controller.suggestedTracks;
  }

  @override
  void dispose() {
    _onlineDebounce?.cancel();
    _textController.dispose();
    super.dispose();
  }

  List<Track> _defaultOffline() {
    const cap = 30;
    final ai = widget.controller.aiRecommendations;
    final lib = widget.controller.libraryTracks;
    if (ai.isEmpty) return lib.take(cap).toList(growable: false);
    final seen = <String>{};
    final out = <Track>[];
    for (final t in ai) {
      if (out.length >= cap) break;
      if (seen.add(t.id)) out.add(t);
    }
    for (final t in lib) {
      if (out.length >= cap) break;
      if (seen.add(t.id)) out.add(t);
    }
    return out;
  }

  void _onQueryChanged(String value) {
    _query = value;
    _onlineDebounce?.cancel();
    final generation = ++_searchGeneration;
    if (value.trim().isEmpty) {
      setState(() {
        _isLoadingOnline = false;
        _onlineError = null;
        _localResults = _defaultOffline();
        _onlineResults = widget.controller.suggestedTracks;
      });
      return;
    }
    setState(() {
      _onlineError = null;
      if (widget.controller.libraryTracks.length <= 200) {
        _localResults = widget.controller.searchLibrary(value);
      }
    });
    widget.controller.logger.info('Search: "$value"');
    final shouldSearchOnline =
        _scope != _SearchScope.offline &&
        value.trim().length >= 2 &&
        widget.controller.onSearchPlugins != null;
    if (shouldSearchOnline) {
      setState(() => _isLoadingOnline = true);
      _onlineDebounce = Timer(
        const Duration(milliseconds: 220),
        () => unawaited(_runAsyncSearch(value, generation)),
      );
    } else {
      unawaited(_runAsyncSearch(value, generation));
    }
  }

  Future<void> _runAsyncSearch(String value, int generation) async {
    final shouldSearchOnline =
        _scope != _SearchScope.offline &&
        value.trim().length >= 2 &&
        widget.controller.onSearchPlugins != null;
    if (shouldSearchOnline && mounted) {
      setState(() {
        _isLoadingOnline = true;
        _onlineError = null;
      });
    }
    final local = _scope == _SearchScope.online
        ? const <Track>[]
        : await widget.controller.searchLibraryAsync(value);
    var online = const <Track>[];
    String? onlineError;
    if (shouldSearchOnline) {
      try {
        online = await widget.controller.searchPlugins(value);
      } on Object catch (error) {
        onlineError = error.toString().replaceFirst('Exception: ', '');
      }
    }
    if (!mounted || generation != _searchGeneration) {
      return;
    }
    setState(() {
      _isLoadingOnline = false;
      _onlineError = onlineError;
      _localResults = local;
      _onlineResults = online;
    });
  }

  List<Track> _visibleResults() {
    if (_query.trim().isEmpty && _scope != _SearchScope.online) {
      _localResults = _defaultOffline();
    }
    return switch (_scope) {
      _SearchScope.offline => _localResults,
      _SearchScope.online => _onlineResults,
      _SearchScope.stations => () {
        final q = _query.trim().toLowerCase();
        final seen = <String>{};
        final stations = <Track>[
          for (final t in widget.controller.libraryTracks)
            if (t.isLiveStream && seen.add('${t.sourceId}:${t.id}')) t,
          for (final t in widget.controller.radioStations)
            if (seen.add('${t.sourceId}:${t.id}')) t,
        ];
        if (q.isEmpty) return stations;
        return stations
            .where(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.artist.toLowerCase().contains(q) ||
                  (t.album?.toLowerCase().contains(q) ?? false),
            )
            .toList(growable: false);
      }(),
      _SearchScope.all => () {
        final seen = <String>{
          for (final t in _localResults) '${t.sourceId}:${t.id}',
        };
        return [
          ..._localResults,
          for (final t in _onlineResults)
            if (seen.add('${t.sourceId}:${t.id}')) t,
        ];
      }(),
    };
  }

  List<({String albumTitle, List<Track> tracks})> _matchedAlbums(
    List<Track> tracks,
  ) {
    final grouped = <String, List<Track>>{};
    final q = _query.trim().toLowerCase();
    for (final t in tracks) {
      final album = t.album?.trim();
      if (album == null || album.isEmpty) continue;
      if (q.isNotEmpty &&
          !album.toLowerCase().contains(q) &&
          !t.artist.toLowerCase().contains(q) &&
          !t.title.toLowerCase().contains(q)) {
        continue;
      }
      grouped.putIfAbsent(album, () => <Track>[]).add(t);
    }
    return [
      for (final e in grouped.entries) (albumTitle: e.key, tracks: e.value),
    ];
  }

  List<({String artistName, List<Track> tracks})> _matchedArtists(
    List<Track> tracks,
  ) {
    final grouped = <String, ({String displayName, List<Track> tracks})>{};
    final q = _query.trim().toLowerCase();
    for (final t in tracks) {
      final parsed = MultiArtistParser.parse(MetadataCleaner.clean(t.artist));
      final names = parsed.isEmpty
          ? [
              MultiArtistParser.normalizeDisplay(
                MetadataCleaner.clean(t.artist),
              ),
            ]
          : parsed;
      for (final name in names) {
        if (q.isNotEmpty &&
            !name.toLowerCase().contains(q) &&
            !t.title.toLowerCase().contains(q)) {
          continue;
        }
        final key = MultiArtistParser.canonicalKey(name);
        if (key.isEmpty) continue;
        final existing = grouped[key];
        if (existing == null) {
          grouped[key] = (displayName: name, tracks: <Track>[t]);
        } else if (!existing.tracks.any((x) => x.id == t.id)) {
          existing.tracks.add(t);
        }
      }
    }
    return [
      for (final v in grouped.values)
        (artistName: v.displayName, tracks: v.tracks),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final results = _visibleResults();
        final albums = _matchedAlbums(results);
        final artists = _matchedArtists(results);
        final isSearching =
            _isLoadingOnline || widget.controller.isSearchingPlugins;
        final colors = context.theme.colors;
        final accent = widget.controller.activeAccentColor(colors.primary);

        final showSongs =
            _scope == _SearchScope.stations ||
            _entityFilter == _SearchEntityFilter.all ||
            _entityFilter == _SearchEntityFilter.songs;
        final showAlbums =
            _scope != _SearchScope.stations &&
            (_entityFilter == _SearchEntityFilter.all ||
                _entityFilter == _SearchEntityFilter.albums);
        final showArtists =
            _scope != _SearchScope.stations &&
            (_entityFilter == _SearchEntityFilter.all ||
                _entityFilter == _SearchEntityFilter.artists);

        final hasAnyMatch =
            (showSongs && results.isNotEmpty) ||
            (showAlbums && albums.isNotEmpty) ||
            (showArtists && artists.isNotEmpty);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1600),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    key: const Key('search_hero_banner'),
                    padding: const EdgeInsets.only(top: 4, bottom: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Search',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: colors.foreground,
                          ),
                        ),
                        Text(
                          widget.controller.isOffline
                              ? 'Local library only'
                              : 'Local library, Mornye plugins & radio',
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
                  const SizedBox(height: 10),
                  FTextField(
                    control: FTextFieldControl.managed(
                      controller: _textController,
                      onChange: (value) => _onQueryChanged(value.text),
                    ),
                    onSubmit: (value) {
                      _onlineDebounce?.cancel();
                      if (value.trim().isNotEmpty) {
                        unawaited(_runAsyncSearch(value, ++_searchGeneration));
                      }
                    },
                    hint: 'Search songs, albums, artists & online streams...',
                    clearable: (value) => value.text.isNotEmpty,
                    prefixBuilder: (context, style, variants) =>
                        FTextField.prefixIconBuilder(
                          context,
                          style,
                          variants,
                          const Icon(FLucideIcons.search),
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final scope in _SearchScope.values)
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: _scope == scope
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () {
                            widget.controller.logger.info(
                              'Search: scope -> ${scope.label}',
                            );
                            setState(() => _scope = scope);
                            if (_query.trim().isNotEmpty) {
                              unawaited(
                                _runAsyncSearch(_query, ++_searchGeneration),
                              );
                            }
                          },
                          child: Text(scope.label),
                        ),
                      for (final entity in _SearchEntityFilter.values)
                        FButton(
                          key: Key('search_entity_${entity.name}'),
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: _entityFilter == entity
                              ? FButtonVariant.secondary
                              : FButtonVariant.ghost,
                          onPress: () {
                            widget.controller.logger.info(
                              'Search: entity filter -> ${entity.label}',
                            );
                            setState(() => _entityFilter = entity);
                          },
                          child: Text(entity.label),
                        ),
                    ],
                  ),
                  if (isSearching) ...[
                    const SizedBox(height: 10),
                    Row(
                      key: const Key('online_search_loader'),
                      children: [
                        Icon(
                          FLucideIcons.loaderCircle,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Searching online sources…',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_onlineError != null && !isSearching) ...[
                    const SizedBox(height: 10),
                    FAlert(
                      variant: FAlertVariant.destructive,
                      icon: const Icon(FLucideIcons.wifiOff),
                      title: const Text('Online search failed'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_onlineError!),
                          const SizedBox(height: 8),
                          FButton(
                            key: const Key('online_search_retry_btn'),
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.outline,
                            prefix: const Icon(
                              FLucideIcons.refreshCw,
                              size: 13,
                            ),
                            onPress: () => unawaited(
                              _runAsyncSearch(_query, ++_searchGeneration),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: !hasAnyMatch
                        ? Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: isSearching
                                  ? const TrackListSkeleton(itemCount: 5)
                                  : _onlineError != null
                                  ? const SizedBox.shrink()
                                  : (_scope == _SearchScope.online &&
                                        _query.trim().length < 2)
                                  ? const FAlert(
                                      icon: Icon(FLucideIcons.globe),
                                      title: Text('Search online sources'),
                                      subtitle: Text(
                                        'Type at least 2 characters to search YouTube Music and enabled streaming plugins.',
                                      ),
                                    )
                                  : FAlert(
                                      icon: const Icon(FLucideIcons.searchX),
                                      title: Text(
                                        'No matching results for "$_query"',
                                      ),
                                      subtitle: const Text(
                                        'Try a broader keyword or switch search scope.',
                                      ),
                                    ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.only(bottom: 104),
                            children: [
                              if (showAlbums && albums.isNotEmpty) ...[
                                _sectionLabel(context, 'ALBUMS'),
                                const SizedBox(height: 6),
                                for (final entry in albums.take(
                                  _entityFilter == _SearchEntityFilter.albums
                                      ? albums.length
                                      : 4,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: FTile(
                                      key: Key(
                                        'search_album_${entry.albumTitle}',
                                      ),
                                      prefix: TrackArtwork(
                                        uri: widget.controller
                                            .resolvedArtworkUri(
                                              entry.tracks.first,
                                            ),
                                        thumbnailUri: widget.controller
                                            .resolvedThumbnailUri(
                                              entry.tracks.first,
                                            ),
                                        size: 42,
                                        borderRadius: 10,
                                        icon: FLucideIcons.disc3,
                                        colorSeed: entry.albumTitle,
                                        heroTag:
                                            'album_art_${entry.tracks.first.sourceId}_${entry.tracks.first.id}',
                                      ),
                                      title: Text(
                                        MetadataCleaner.clean(entry.albumTitle),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        '${MultiArtistParser.normalizeDisplay(MetadataCleaner.clean(entry.tracks.first.artist))} • ${entry.tracks.length} ${entry.tracks.length == 1 ? 'track' : 'tracks'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      suffix: const Icon(
                                        FLucideIcons.chevronRight,
                                        size: 16,
                                      ),
                                      onPress: () {
                                        if (widget.onOpenAlbum != null) {
                                          widget.onOpenAlbum!(
                                            entry.albumTitle,
                                            entry.tracks,
                                          );
                                        } else {
                                          widget.controller.playTracks(
                                            entry.tracks,
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                const SizedBox(height: 10),
                              ],
                              if (showArtists && artists.isNotEmpty) ...[
                                _sectionLabel(context, 'ARTISTS'),
                                const SizedBox(height: 6),
                                for (final entry in artists.take(
                                  _entityFilter == _SearchEntityFilter.artists
                                      ? artists.length
                                      : 4,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: FTile(
                                      key: Key(
                                        'search_artist_${entry.artistName}',
                                      ),
                                      prefix: TrackArtwork(
                                        uri: widget.controller
                                            .resolvedArtworkUri(
                                              entry.tracks.first,
                                            ),
                                        thumbnailUri: widget.controller
                                            .resolvedThumbnailUri(
                                              entry.tracks.first,
                                            ),
                                        size: 42,
                                        borderRadius: 999,
                                        icon: FLucideIcons.userRound,
                                        colorSeed: entry.artistName,
                                        heroTag:
                                            'artist_art_${entry.artistName}',
                                      ),
                                      title: Text(
                                        entry.artistName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        '${entry.tracks.length} ${entry.tracks.length == 1 ? 'track' : 'tracks'}',
                                      ),
                                      suffix: const Icon(
                                        FLucideIcons.chevronRight,
                                        size: 16,
                                      ),
                                      onPress: () => Navigator.of(context).push(
                                        PageRouteBuilder<void>(
                                          pageBuilder: (_, _, _) => ArtistView(
                                            artistName: entry.artistName,
                                            tracks: entry.tracks,
                                            controller: widget.controller,
                                            onOpenAlbum: widget.onOpenAlbum,
                                          ),
                                          transitionsBuilder:
                                              (_, animation, _, child) =>
                                                  FadeTransition(
                                                    opacity: animation,
                                                    child: child,
                                                  ),
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 10),
                              ],
                              if (showSongs && results.isNotEmpty) ...[
                                if (_entityFilter == _SearchEntityFilter.all ||
                                    _scope == _SearchScope.stations)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: _sectionLabel(
                                      context,
                                      _scope == _SearchScope.stations
                                          ? 'STATIONS'
                                          : 'SONGS',
                                    ),
                                  ),
                                for (final track in results)
                                  RepaintBoundary(
                                    key: ValueKey('search_track_${track.id}'),
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: GestureDetector(
                                        onLongPress: () => showTrackActionSheet(
                                          context,
                                          controller: widget.controller,
                                          track: track,
                                          onOpenAlbum: widget.onOpenAlbum,
                                        ),
                                        onSecondaryTapUp: (_) =>
                                            showTrackActionSheet(
                                              context,
                                              controller: widget.controller,
                                              track: track,
                                              onOpenAlbum: widget.onOpenAlbum,
                                            ),
                                        child: FTile(
                                          title: Text(
                                            MetadataCleaner.clean(track.title),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          subtitle: Text(
                                            track.album == null
                                                ? MultiArtistParser.normalizeDisplay(
                                                    MetadataCleaner.clean(
                                                      track.artist,
                                                    ),
                                                  )
                                                : '${MultiArtistParser.normalizeDisplay(MetadataCleaner.clean(track.artist))} • ${MetadataCleaner.clean(track.album!)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          prefix: TrackArtwork(
                                            uri: widget.controller
                                                .resolvedArtworkUri(track),
                                            thumbnailUri: widget.controller
                                                .resolvedThumbnailUri(track),
                                            size: 42,
                                            borderRadius: 10,
                                            colorSeed:
                                                track.album ?? track.artist,
                                          ),
                                          details: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (track.sourceId !=
                                                  'local') ...[
                                                FBadge(
                                                  key: Key(
                                                    'search_source_badge_${track.id}',
                                                  ),
                                                  variant:
                                                      FBadgeVariant.secondary,
                                                  child: Text(
                                                    track.sourceId == 'yt_music'
                                                        ? 'YT MUSIC'
                                                        : track.sourceId
                                                              .toUpperCase(),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              if (track.sourceId != 'local' &&
                                                  !track.isLiveStream) ...[
                                                Builder(
                                                  builder: (context) {
                                                    final dlProg = widget
                                                        .controller
                                                        .downloadProgressFor(
                                                          track.id,
                                                        );
                                                    final isDl = widget
                                                        .controller
                                                        .isTrackDownloaded(
                                                          track.id,
                                                        );
                                                    if (dlProg != null) {
                                                      return Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              right: 4,
                                                            ),
                                                        child: Text(
                                                          '${(dlProg * 100).round()}%',
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                        ),
                                                      );
                                                    }
                                                    return FButton.icon(
                                                      key: Key(
                                                        'download_track_${track.id}',
                                                      ),
                                                      variant:
                                                          FButtonVariant.ghost,
                                                      size:
                                                          FButtonSizeVariant.xs,
                                                      onPress: isDl
                                                          ? null
                                                          : () => unawaited(
                                                              widget.controller
                                                                  .downloadTrack(
                                                                    track,
                                                                  ),
                                                            ),
                                                      child: Icon(
                                                        isDl
                                                            ? FLucideIcons.check
                                                            : FLucideIcons
                                                                  .download,
                                                        size: 15,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                              Text(_format(track.duration)),
                                              const SizedBox(width: 4),
                                              FButton.icon(
                                                variant: FButtonVariant.ghost,
                                                size: FButtonSizeVariant.xs,
                                                onPress: () => widget.controller
                                                    .addToQueue(track),
                                                child: const Icon(
                                                  FLucideIcons.listPlus,
                                                  size: 15,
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
                                                        title: const Text(
                                                          'Play next',
                                                        ),
                                                        onPress: () => widget
                                                            .controller
                                                            .playNext(track),
                                                      ),
                                                      FItem(
                                                        prefix: const Icon(
                                                          FLucideIcons.plus,
                                                          size: 15,
                                                        ),
                                                        title: const Text(
                                                          'Add to queue',
                                                        ),
                                                        onPress: () => widget
                                                            .controller
                                                            .addToQueue(track),
                                                      ),
                                                      FItem(
                                                        prefix: const Icon(
                                                          FLucideIcons.radio,
                                                          size: 15,
                                                        ),
                                                        title: const Text(
                                                          'Start radio',
                                                        ),
                                                        onPress: () => widget
                                                            .controller
                                                            .startRadio(
                                                              seed: track,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                                builder:
                                                    (
                                                      context,
                                                      popoverController,
                                                      _,
                                                    ) => FButton.icon(
                                                      variant:
                                                          FButtonVariant.ghost,
                                                      size:
                                                          FButtonSizeVariant.xs,
                                                      onPress: popoverController
                                                          .toggle,
                                                      child: const Icon(
                                                        FLucideIcons
                                                            .ellipsisVertical,
                                                        size: 16,
                                                      ),
                                                    ),
                                              ),
                                            ],
                                          ),
                                          onPress: () => widget.controller
                                              .playTrack(track),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              if (isSearching)
                                const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: TrackListSkeleton(itemCount: 4),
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
    );
  }

  Widget _sectionLabel(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: context.theme.colors.mutedForeground,
      ),
    );
  }

  String _format(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
