import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

enum _LibraryTab { tracks, albums, artists }

class LibraryView extends StatefulWidget {
  const LibraryView({
    required this.controller,
    this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  _LibraryTab _tab = _LibraryTab.tracks;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final tracks = widget.controller.sortedLibraryTracks;
    final colors = context.theme.colors;

    if (tracks.isEmpty) {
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
                    style: TextStyle(color: colors.mutedForeground, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  FButton(
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.refreshCw, size: 16),
                    onPress: widget.controller.rescanLibrary,
                    child: const Text('Scan for music'),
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

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1020),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _headerControls(context, tracks.length),
              const SizedBox(height: 10),
              _modeAndSortBar(context),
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
              Expanded(
                child: switch (_tab) {
                  _LibraryTab.tracks => _tracksList(context, tracks),
                  _LibraryTab.albums => _albumsGrid(context, tracks),
                  _LibraryTab.artists => _artistsList(context, tracks),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerControls(BuildContext context, int count) {
    final colors = context.theme.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$count tracks',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.mutedForeground,
            fontWeight: FontWeight.w500,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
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
          ],
        ),
      ],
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
          ],
        ),
        Wrap(
          spacing: 4,
          children: [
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
    onPress: () => setState(() => _tab = tab),
    child: Text(label),
  );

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

  Widget _tracksList(BuildContext context, List<Track> tracks) {
    final currentId = widget.controller.currentTrack?.id;
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);

    return ListView.separated(
      scrollCacheExtent: const ScrollCacheExtent.pixels(480),
      itemCount: tracks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final track = tracks[index];
        final isCurrent = track.id == currentId;
        return RepaintBoundary(
          child: FTile(
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isCurrent
                ? TextStyle(color: accent, fontWeight: FontWeight.w600)
                : null,
          ),
          subtitle: Text(
            track.album == null
                ? track.artist
                : '${track.artist} • ${track.album}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          prefix: TrackArtwork(
            uri: widget.controller.resolvedArtworkUri(track),
            size: 42,
            borderRadius: 6,
            icon: isCurrent ? FLucideIcons.volume2 : FLucideIcons.music,
            active: isCurrent,
            colorSeed: track.album ?? track.artist,
          ),
          details: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (track.sourceId != 'local') ...[
                FBadge(
                  variant: FBadgeVariant.secondary,
                  child: Text(track.sourceId.toUpperCase()),
                ),
                const SizedBox(width: 6),
              ],
              if (isCurrent) ...[
                AudioEqualizerBars(
                  isPlaying: widget.controller.isPlaying,
                  color: accent,
                  size: 14,
                ),
                const SizedBox(width: 8),
              ],
              Text(_format(track.duration)),
              const SizedBox(width: 4),
              FPopoverMenu(
                menu: [
                  FItemGroup(
                    children: [
                      FItem(
                        prefix: const Icon(FLucideIcons.listPlus, size: 15),
                        title: const Text('Play next'),
                        onPress: () => widget.controller.playNext(track),
                      ),
                      FItem(
                        prefix: const Icon(FLucideIcons.plus, size: 15),
                        title: const Text('Add to queue'),
                        onPress: () => widget.controller.addToQueue(track),
                      ),
                      FItem(
                        prefix: const Icon(FLucideIcons.radio, size: 15),
                        title: const Text('Start radio'),
                        onPress: () => widget.controller.startRadio(seed: track),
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
            ],
          ),
          onPress: () => widget.controller.playTracks(tracks, startIndex: index),
          ),
        );
      },
    );
  }

  Widget _albumsGrid(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final grouped = <String, List<Track>>{};
    for (final track in tracks) {
      final key = (track.album?.trim().isNotEmpty ?? false)
          ? track.album!
          : 'Singles & Unknown Album';
      grouped.putIfAbsent(key, () => <Track>[]).add(track);
    }
    final entries = grouped.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

    return GridView.builder(
      key: const Key('albums_grid'),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final albumTitle = entries[index].key;
        final albumTracks = entries[index].value;
        final lead = albumTracks.first;
        return GestureDetector(
          onTap: () {
            if (widget.onOpenAlbum != null) {
              widget.onOpenAlbum!(albumTitle, albumTracks);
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
                    '${lead.artist} • ${albumTracks.length} ${albumTracks.length == 1 ? 'track' : 'tracks'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.mutedForeground),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _artistsList(BuildContext context, List<Track> tracks) {
    final colors = context.theme.colors;
    final grouped = <String, List<Track>>{};
    for (final track in tracks) {
      grouped.putIfAbsent(track.artist, () => <Track>[]).add(track);
    }
    final entries = grouped.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

    return ListView.separated(
      key: const Key('artists_list'),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final artist = entries[index].key;
        final artistTracks = entries[index].value;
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
              Text(
                '${artistTracks.length}',
                style: TextStyle(color: colors.mutedForeground),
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
    );
  }
}

String _format(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
