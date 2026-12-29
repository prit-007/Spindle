import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/collapsing_hero_sliver_header.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Album Detail View: poster header, album metadata, Play/Shuffle actions,
/// and numbered tracklist.
class AlbumView extends StatelessWidget {
  const AlbumView({
    required this.controller,
    required this.albumTitle,
    required this.tracks,
    required this.onBack,
    super.key,
  });

  final PlayerController controller;
  final String albumTitle;
  final List<Track> tracks;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final lead = tracks.first;
    final totalDuration = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    final accent = controller.activeAccentColor(colors.primary);

    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.trackListenable,
        controller.libraryListenable,
      ]),
      builder: (context, _) {
        final currentId = controller.currentTrack?.id;
        final heroArtSize = (MediaQuery.sizeOf(context).width * 0.24).clamp(
          92.0,
          148.0,
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: CustomScrollView(
              slivers: [
                CollapsingHeroSliverHeader(
                  expandedHeight: 60,
                  collapsedHeight: 48,
                  builder: (context, collapseProgress) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        FButton.icon(
                          key: const Key('album_back_button'),
                          variant: FButtonVariant.ghost,
                          size: FButtonSizeVariant.sm,
                          onPress: onBack,
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(FLucideIcons.arrowLeft, size: 16),
                              SizedBox(width: 6),
                              Text('Back'),
                            ],
                          ),
                        ),
                        if (collapseProgress > 0.4) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: Opacity(
                              opacity: ((collapseProgress - 0.4) / 0.6).clamp(
                                0.0,
                                1.0,
                              ),
                              child: Text(
                                albumTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  sliver: SliverList.list(
                    children: [
                      FCard(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              TrackArtwork(
                                uri: controller.resolvedArtworkUri(lead),
                                thumbnailUri: controller.resolvedThumbnailUri(
                                  lead,
                                ),
                                size: heroArtSize,
                                borderRadius: 12,
                                icon: FLucideIcons.disc3,
                                heroTag:
                                    'album_art_${lead.sourceId}_${lead.id}',
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      albumTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      lead.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.mutedForeground,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        if (lead.year != null) '${lead.year}',
                                        '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'}',
                                        _formatTotal(totalDuration),
                                      ].join(' • '),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.mutedForeground,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        FButton(
                                          size: FButtonSizeVariant.sm,
                                          mainAxisSize: MainAxisSize.min,
                                          prefix: const Icon(
                                            FLucideIcons.play,
                                            size: 16,
                                          ),
                                          onPress: () {
                                            controller.logger.info(
                                              'Album: play "$albumTitle"',
                                            );
                                            controller.playTracks(tracks);
                                          },
                                          child: const Text('Play'),
                                        ),
                                        FButton(
                                          variant: FButtonVariant.outline,
                                          size: FButtonSizeVariant.sm,
                                          mainAxisSize: MainAxisSize.min,
                                          prefix: const Icon(
                                            FLucideIcons.shuffle,
                                            size: 16,
                                          ),
                                          onPress: () {
                                            controller.logger.info(
                                              'Album: shuffle "$albumTitle"',
                                            );
                                            if (!controller.shuffleEnabled) {
                                              controller.toggleShuffle();
                                            }
                                            controller.playTracks(tracks);
                                          },
                                          child: const Text('Shuffle'),
                                        ),
                                        FButton.icon(
                                          key: const Key('album_like_btn'),
                                          variant:
                                              controller.isAlbumLiked(
                                                albumTitle,
                                              )
                                              ? FButtonVariant.primary
                                              : FButtonVariant.outline,
                                          size: FButtonSizeVariant.sm,
                                          onPress: () =>
                                              controller.toggleLikeAlbum(
                                                albumTitle,
                                                tracks,
                                              ),
                                          child: const Icon(
                                            FLucideIcons.thumbsUp,
                                            size: 15,
                                          ),
                                        ),
                                        FButton.icon(
                                          key: const Key('album_dislike_btn'),
                                          variant:
                                              controller.isAlbumDisliked(
                                                albumTitle,
                                              )
                                              ? FButtonVariant.destructive
                                              : FButtonVariant.outline,
                                          size: FButtonSizeVariant.sm,
                                          onPress: () =>
                                              controller.toggleDislikeAlbum(
                                                albumTitle,
                                                tracks,
                                              ),
                                          child: const Icon(
                                            FLucideIcons.thumbsDown,
                                            size: 15,
                                          ),
                                        ),
                                        if (tracks.any(
                                          (t) =>
                                              t.sourceId != 'local' &&
                                              !t.isLiveStream,
                                        ))
                                          Builder(
                                            builder: (context) {
                                              final allSaved = tracks
                                                  .where((t) => !t.isLiveStream)
                                                  .every(
                                                    (t) => controller
                                                        .isTrackDownloaded(
                                                          t.id,
                                                        ),
                                                  );
                                              return FButton(
                                                key: const Key(
                                                  'album_download_all_btn',
                                                ),
                                                variant: FButtonVariant.outline,
                                                size: FButtonSizeVariant.sm,
                                                mainAxisSize: MainAxisSize.min,
                                                prefix: Icon(
                                                  allSaved
                                                      ? FLucideIcons.circleCheck
                                                      : FLucideIcons.download,
                                                  size: 15,
                                                ),
                                                onPress: allSaved
                                                    ? null
                                                    : () {
                                                        for (final t
                                                            in tracks) {
                                                          if (t.sourceId !=
                                                                  'local' &&
                                                              !t.isLiveStream &&
                                                              !controller
                                                                  .isTrackDownloaded(
                                                                    t.id,
                                                                  )) {
                                                            unawaited(
                                                              controller
                                                                  .downloadTrack(
                                                                    t,
                                                                  ),
                                                            );
                                                          }
                                                        }
                                                      },
                                                child: Text(
                                                  allSaved
                                                      ? 'Offline Ready'
                                                      : 'Save Offline',
                                                ),
                                              );
                                            },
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
                      const SizedBox(height: 16),
                      for (final (index, track) in tracks.indexed) ...[
                        FTile(
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: track.id == currentId
                                ? TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  )
                                : null,
                          ),
                          subtitle: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          prefix: SizedBox(
                            width: 28,
                            child: Text(
                              '${track.trackNumber ?? index + 1}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: track.id == currentId
                                    ? accent
                                    : colors.mutedForeground,
                              ),
                            ),
                          ),
                          details: Text(_formatTrack(track.duration)),
                          onPress: () {
                            controller.logger.info(
                              'Album: play track "${track.title}"',
                            );
                            controller.playTracks(tracks, startIndex: index);
                          },
                        ),
                        const SizedBox(height: 6),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _formatTrack(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

String _formatTotal(Duration d) {
  final m = d.inMinutes;
  return '$m min';
}
