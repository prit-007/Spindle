import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/marquee_text.dart';
import 'package:app_ui/src/widgets/save_offline_button.dart';
import 'package:app_ui/src/widgets/studio_mood_painter.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Dedicated artist stage with AI "This Is [Artist]" radio, organic portrait
/// fetched from YouTube Music, Like/Dislike controls, and Albums & EPs shelves.
class ArtistView extends StatefulWidget {
  const ArtistView({
    required this.artistName,
    required this.tracks,
    required this.controller,
    this.onOpenAlbum,
    super.key,
  });

  final String artistName;
  final List<Track> tracks;
  final PlayerController controller;
  final void Function(String albumTitle, List<Track> albumTracks)? onOpenAlbum;

  @override
  State<ArtistView> createState() => _ArtistViewState();
}

class _ArtistViewState extends State<ArtistView> {
  Uri? _artistPortraitUri;

  @override
  void initState() {
    super.initState();
    _loadArtistPortrait();
  }

  @override
  void didUpdateWidget(covariant ArtistView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artistName != widget.artistName) {
      _artistPortraitUri = null;
      _loadArtistPortrait();
    }
  }

  Future<void> _loadArtistPortrait() async {
    final uri = await widget.controller.fetchArtistImage(widget.artistName);
    if (mounted && uri != null) {
      setState(() => _artistPortraitUri = uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final controller = widget.controller;
    final artistName = widget.artistName;
    final tracks = widget.tracks;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.trackListenable,
        controller.libraryListenable,
      ]),
      builder: (context, _) {
        final accent = controller.activeAccentColor(colors.primary);
        final albums = <String, List<Track>>{};
        var totalDuration = Duration.zero;
        for (final track in tracks) {
          totalDuration += track.duration;
          final albumName = (track.album == null || track.album!.trim().isEmpty)
              ? 'Singles & Loosies'
              : track.album!;
          albums.putIfAbsent(albumName, () => <Track>[]).add(track);
        }

        final heroArt =
            _artistPortraitUri ??
            (tracks.isNotEmpty
                ? controller.resolvedArtworkUri(tracks.first)
                : null);
        final currentId = controller.currentTrack?.id;
        final artistTrackIds = tracks.map((t) => t.id).toSet();
        final topTracks = controller.mostPlayedTracks
            .where((t) => artistTrackIds.contains(t.id))
            .take(5)
            .toList(growable: false);
        final displayTracks = topTracks.isNotEmpty
            ? topTracks
            : tracks.take(5).toList(growable: false);
        final isLiked = controller.isArtistLiked(artistName);
        final isDisliked = controller.isArtistDisliked(artistName);
        final onOpenAlbum = widget.onOpenAlbum;

        return FScaffold(
          header: FHeader.nested(
            title: Text(
              artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            prefixes: [
              FHeaderAction.back(
                onPress: () {
                  controller.logger.info(
                    'Navigation: closed artist "$artistName"',
                  );
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF13151A),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: StudioMoodWavePainter(
                                accent: accent,
                                seed: artistName.hashCode,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.6),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: ClipOval(
                                        child: TrackArtwork(
                                          uri: heroArt,
                                          thumbnailUri:
                                              _artistPortraitUri ??
                                              (tracks.isNotEmpty
                                                  ? controller
                                                        .resolvedThumbnailUri(
                                                          tracks.first,
                                                        )
                                                  : null),
                                          size:
                                              (MediaQuery.sizeOf(context)
                                                          .width *
                                                      0.18)
                                                  .clamp(76.0, 118.0),
                                          borderRadius: 59,
                                          colorSeed: artistName,
                                          heroTag: 'artist_art_$artistName',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'ARTIST STAGE',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.2,
                                              color: accent,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          MarqueeText(
                                            artistName,
                                            style: const TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${tracks.length} tracks • ${albums.length} releases • ${totalDuration.inMinutes}m',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: colors.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    FButton.icon(
                                      key: const Key('artist_like_btn'),
                                      variant: isLiked
                                          ? FButtonVariant.primary
                                          : FButtonVariant.ghost,
                                      onPress: () =>
                                          controller.toggleLikeArtist(
                                            artistName,
                                            artistTracks: tracks,
                                          ),
                                      child: const Icon(
                                        FLucideIcons.thumbsUp,
                                        size: 17,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    FButton.icon(
                                      key: const Key('artist_dislike_btn'),
                                      variant: isDisliked
                                          ? FButtonVariant.destructive
                                          : FButtonVariant.ghost,
                                      onPress: () =>
                                          controller.toggleDislikeArtist(
                                            artistName,
                                            artistTracks: tracks,
                                          ),
                                      child: const Icon(
                                        FLucideIcons.thumbsDown,
                                        size: 17,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FButton(
                                      key: const Key(
                                        'artist_this_is_radio_btn',
                                      ),
                                      size: FButtonSizeVariant.sm,
                                      mainAxisSize: MainAxisSize.min,
                                      prefix: const Icon(
                                        FLucideIcons.sparkles,
                                        size: 15,
                                      ),
                                      onPress: tracks.isEmpty
                                          ? null
                                          : () => controller.startRadio(
                                              seed: tracks.first,
                                            ),
                                      child: Text('This Is $artistName'),
                                    ),
                                    FButton(
                                      size: FButtonSizeVariant.sm,
                                      mainAxisSize: MainAxisSize.min,
                                      variant: FButtonVariant.secondary,
                                      prefix: const Icon(
                                        FLucideIcons.play,
                                        size: 15,
                                      ),
                                      onPress: tracks.isEmpty
                                          ? null
                                          : () => controller.playTracks(tracks),
                                      child: const Text('Play All'),
                                    ),
                                    FButton(
                                      size: FButtonSizeVariant.sm,
                                      mainAxisSize: MainAxisSize.min,
                                      variant: FButtonVariant.outline,
                                      prefix: const Icon(
                                        FLucideIcons.shuffle,
                                        size: 15,
                                      ),
                                      onPress: tracks.isEmpty
                                          ? null
                                          : () {
                                              final shuffled = List<Track>.from(
                                                tracks,
                                              )..shuffle();
                                              controller.playTracks(shuffled);
                                            },
                                      child: const Text('Shuffle'),
                                    ),
                                    SaveOfflineBatchButton(
                                      buttonKey: const Key(
                                        'artist_download_all_btn',
                                      ),
                                      controller: controller,
                                      tracks: tracks,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'ALBUMS & EPS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (albums.isEmpty)
                    const TrackListSkeleton(itemCount: 3)
                  else
                    SizedBox(
                      height: 148,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: albums.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, idx) {
                          final entry = albums.entries.elementAt(idx);
                          final albumTracks = entry.value;
                          return GestureDetector(
                            onTap: () {
                              if (onOpenAlbum != null) {
                                onOpenAlbum(entry.key, albumTracks);
                              } else {
                                controller.playTracks(albumTracks);
                              }
                            },
                            child: SizedBox(
                              width: 118,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TrackArtwork(
                                    uri: controller.resolvedArtworkUri(
                                      albumTracks.first,
                                    ),
                                    thumbnailUri: controller
                                        .resolvedThumbnailUri(
                                          albumTracks.first,
                                        ),
                                    size: 108,
                                    borderRadius: 12,
                                    colorSeed: entry.key,
                                    heroTag:
                                        'album_art_${albumTracks.first.sourceId}_${albumTracks.first.id}',
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    entry.key,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'TOP 5 MOST PLAYED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final (i, track) in displayTracks.indexed) ...[
                    FTile(
                      title: Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: track.id == currentId
                            ? TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              )
                            : null,
                      ),
                      subtitle: track.album != null
                          ? Text(
                              track.album!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      prefix: TrackArtwork(
                        uri: controller.resolvedArtworkUri(track),
                        thumbnailUri: controller.resolvedThumbnailUri(track),
                        size: 40,
                        borderRadius: 6,
                      ),
                      details: track.id == currentId
                          ? AudioEqualizerBars(
                              isPlaying: controller.isPlaying,
                              color: accent,
                              size: 14,
                            )
                          : Text(_format(track.duration)),
                      onPress: () =>
                          controller.playTracks(displayTracks, startIndex: i),
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _format(Duration d) {
    final mins = d.inMinutes;
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
