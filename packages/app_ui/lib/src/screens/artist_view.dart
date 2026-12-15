import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/marquee_text.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Dedicated artist stage with AI "This Is [Artist]" radio, top tracks,
/// and horizontal Albums & EPs shelves.
class ArtistView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final accent = controller.activeAccentColor(colors.primary);
        final albums = <String, List<Track>>{};
        for (final track in tracks) {
          final albumName = (track.album == null || track.album!.trim().isEmpty)
              ? 'Singles & Loosies'
              : track.album!;
          albums.putIfAbsent(albumName, () => <Track>[]).add(track);
        }

        final heroArt = tracks.isNotEmpty
            ? controller.resolvedArtworkUri(tracks.first)
            : null;
        final currentId = controller.currentTrack?.id;
        final artistTrackIds = tracks.map((t) => t.id).toSet();
        final topTracks = controller.mostPlayedTracks
            .where((t) => artistTrackIds.contains(t.id))
            .take(5)
            .toList(growable: false);
        final displayTracks = topTracks.isNotEmpty
            ? topTracks
            : tracks.take(5).toList(growable: false);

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
              constraints: const BoxConstraints(maxWidth: 1020),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  GlassSurface(
                    borderRadius: BorderRadius.circular(20),
                    accentBorderColor: accent,
                    opacity: 0.78,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            TrackArtwork(
                              uri: heroArt,
                              thumbnailUri: tracks.isNotEmpty
                                  ? controller.resolvedThumbnailUri(
                                      tracks.first,
                                    )
                                  : null,
                              size: 76,
                              borderRadius: 16,
                              colorSeed: artistName,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                  const SizedBox(height: 2),
                                  Text(
                                    '${tracks.length} tracks • ${albums.length} releases',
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
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FButton(
                              key: const Key('artist_this_is_radio_btn'),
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
                              prefix: const Icon(FLucideIcons.play, size: 15),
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
                                      final shuffled = List<Track>.from(tracks)
                                        ..shuffle();
                                      controller.playTracks(shuffled);
                                    },
                              child: const Text('Shuffle'),
                            ),
                          ],
                        ),
                      ],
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
                              onOpenAlbum!(entry.key, albumTracks);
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
                                  thumbnailUri: controller.resolvedThumbnailUri(
                                    albumTracks.first,
                                  ),
                                  size: 108,
                                  borderRadius: 12,
                                  colorSeed: entry.key,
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
