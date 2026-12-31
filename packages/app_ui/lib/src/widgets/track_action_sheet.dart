import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Opens a modal bottom sheet with contextual actions for [track]:
/// Play Next, Add to Queue, Start Radio, Go to Album, Go to Artist, and
/// optional queue-specific actions.
Future<void> showTrackActionSheet(
  BuildContext context, {
  required PlayerController controller,
  required Track track,
  void Function(String albumTitle, List<Track> tracks)? onOpenAlbum,
  VoidCallback? onRemoveFromQueue,
  VoidCallback? onMoveToNextInQueue,
}) {
  unawaited(HapticFeedback.mediumImpact());
  final primaryArtist =
      MultiArtistParser.parse(MetadataCleaner.clean(track.artist))
          .firstOrNull ??
      MetadataCleaner.clean(track.artist);
  final albumName = track.album?.trim();
  final hasAlbum = albumName != null && albumName.isNotEmpty;

  return showFSheet<void>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: 0.72,
    builder: (sheetContext) {
      final colors = sheetContext.theme.colors;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: colors.mutedForeground.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    TrackArtwork(
                      uri: controller.resolvedArtworkUri(track),
                      thumbnailUri: controller.resolvedThumbnailUri(track),
                      size: 52,
                      borderRadius: 12,
                      icon: FLucideIcons.disc3,
                      colorSeed: track.album ?? track.artist,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            MetadataCleaner.clean(track.title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MetadataCleaner.clean(track.artist),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.mutedForeground,
                            ),
                          ),
                          if (hasAlbum) ...[
                            const SizedBox(height: 2),
                            Text(
                              albumName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  key: const Key('track_action_primary_bar'),
                  children: [
                    Expanded(
                      child: _PrimaryActionPill(
                        key: onMoveToNextInQueue != null
                            ? const Key('track_primary_play_next')
                            : const Key('track_action_play_next'),
                        icon: FLucideIcons.listStart,
                        label: 'Play Next',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          if (onMoveToNextInQueue != null) {
                            onMoveToNextInQueue();
                          } else {
                            controller.playNext(track);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PrimaryActionPill(
                        key: const Key('track_action_add_queue'),
                        icon: FLucideIcons.listPlus,
                        label: 'Add to Queue',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          controller.addToQueue(track);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PrimaryActionPill(
                        key: const Key('track_primary_playlist'),
                        icon: FLucideIcons.listMusic,
                        label: 'Playlist',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          unawaited(
                            _showAddToPlaylistPicker(
                              context,
                              controller: controller,
                              track: track,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PrimaryActionPill(
                        key: const Key('track_primary_download'),
                        icon: (track.sourceId != 'local' && !track.isLiveStream)
                            ? (controller.isTrackDownloaded(track.id)
                                  ? FLucideIcons.circleCheck
                                  : FLucideIcons.download)
                            : FLucideIcons.radio,
                        label:
                            (track.sourceId != 'local' && !track.isLiveStream)
                            ? (controller.isTrackDownloaded(track.id)
                                  ? 'Saved'
                                  : 'Download')
                            : 'Radio',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          if (track.sourceId != 'local' &&
                              !track.isLiveStream &&
                              !controller.isTrackDownloaded(track.id)) {
                            unawaited(controller.downloadTrack(track));
                          } else if (track.sourceId == 'local') {
                            unawaited(controller.startRadio(seed: track));
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FTileGroup(
                  children: [
                    if (onMoveToNextInQueue != null)
                      FTile(
                        key: const Key('track_action_move_next'),
                        prefix: const Icon(
                          FLucideIcons.arrowUpToLine,
                          size: 18,
                        ),
                        title: const Text('Move to Play Next'),
                        onPress: () {
                          Navigator.of(sheetContext).pop();
                          onMoveToNextInQueue();
                        },
                      ),
                    if (track.sourceId != 'local' && !track.isLiveStream)
                      FTile(
                        key: const Key('action_download_track'),
                        prefix: Icon(
                          controller.isTrackDownloaded(track.id)
                              ? FLucideIcons.circleCheck
                              : FLucideIcons.download,
                          size: 18,
                        ),
                        title: Text(
                          controller.isTrackDownloaded(track.id)
                              ? 'Saved Offline'
                              : 'Save Offline',
                        ),
                        subtitle: Text(
                          controller.isTrackDownloaded(track.id)
                              ? 'Available without internet'
                              : 'Download from ${track.sourceId} plugin',
                        ),
                        onPress: controller.isTrackDownloaded(track.id)
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                unawaited(controller.downloadTrack(track));
                              },
                      ),
                    if (track.sourceId != 'local' &&
                        !track.isLiveStream &&
                        !controller.isTrackDownloaded(track.id) &&
                        (controller.onListTrackQualities != null ||
                            controller.onDownloadTrackWithQuality != null))
                      FTile(
                        key: const Key('action_download_quality'),
                        prefix: const Icon(
                          FLucideIcons.slidersHorizontal,
                          size: 18,
                        ),
                        title: const Text('Download Quality…'),
                        subtitle: const Text(
                          'Pick any quality provided by this plugin',
                        ),
                        onPress: () {
                          Navigator.of(sheetContext).pop();
                          unawaited(
                            showDownloadQualitySheet(
                              context: context,
                              controller: controller,
                              track: track,
                            ),
                          );
                        },
                      ),
                    FTile(
                      key: const Key('track_action_start_radio'),
                      prefix: const Icon(FLucideIcons.radio, size: 18),
                      title: const Text('Start Radio'),
                      subtitle: const Text('Keep current playback if active'),
                      onPress: () {
                        Navigator.of(sheetContext).pop();
                        unawaited(controller.startRadio(seed: track));
                      },
                    ),
                    if (hasAlbum && onOpenAlbum != null)
                      FTile(
                        key: const Key('track_action_go_album'),
                        prefix: const Icon(FLucideIcons.disc3, size: 18),
                        title: const Text('Go to Album'),
                        subtitle: Text(albumName),
                        onPress: () {
                          Navigator.of(sheetContext).pop();
                          controller.logger.info(
                            'Navigation: opened album "$albumName"',
                          );
                          final albumTracks = controller.tracksForAlbum(
                            albumName,
                          );
                          onOpenAlbum(
                            albumName,
                            albumTracks.isEmpty ? [track] : albumTracks,
                          );
                        },
                      ),
                    FTile(
                      key: const Key('track_action_go_artist'),
                      prefix: const Icon(FLucideIcons.userRound, size: 18),
                      title: const Text('Go to Artist'),
                      subtitle: Text(primaryArtist),
                      onPress: () {
                        Navigator.of(sheetContext).pop();
                        controller.logger.info(
                          'Navigation: opened artist "$primaryArtist"',
                        );
                        final artistTracks = controller.tracksForArtist(
                          primaryArtist,
                        );
                        unawaited(
                          Navigator.of(context).push(
                            StudioPageRoute<void>(
                              builder: (_) => ArtistView(
                                artistName: primaryArtist,
                                tracks: artistTracks.isEmpty
                                    ? [track]
                                    : artistTracks,
                                controller: controller,
                                onOpenAlbum: onOpenAlbum,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    FTile(
                      key: const Key('track_action_sleep'),
                      prefix: const Icon(FLucideIcons.clock, size: 18),
                      title: const Text('Sleep timer'),
                      onPress: () {
                        Navigator.of(sheetContext).pop();
                        showFSheet<void>(
                          context: context,
                          side: FLayout.btt,
                          builder: (sleepCtx) => Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Sleep Timer',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                FButton(
                                  key: const Key('sleep_15m_option'),
                                  variant: FButtonVariant.outline,
                                  onPress: () {
                                    controller.startSleepTimer(
                                      const Duration(minutes: 15),
                                    );
                                    Navigator.of(sleepCtx).pop();
                                  },
                                  child: const Text('15 minutes'),
                                ),
                                const SizedBox(height: 8),
                                FButton(
                                  key: const Key('sleep_30m_option'),
                                  variant: FButtonVariant.outline,
                                  onPress: () {
                                    controller.startSleepTimer(
                                      const Duration(minutes: 30),
                                    );
                                    Navigator.of(sleepCtx).pop();
                                  },
                                  child: const Text('30 minutes'),
                                ),
                                const SizedBox(height: 8),
                                FButton(
                                  key: const Key('sleep_end_of_track_option'),
                                  variant: FButtonVariant.outline,
                                  onPress: () {
                                    controller.startEndOfTrackSleepTimer();
                                    Navigator.of(sleepCtx).pop();
                                  },
                                  child: const Text('End of track'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    FTile(
                      key: const Key('track_action_dont_recommend'),
                      prefix: const Icon(FLucideIcons.thumbsDown, size: 18),
                      title: const Text("Don't recommend"),
                      onPress: () {
                        Navigator.of(sheetContext).pop();
                        controller.dontRecommendTrack(track);
                      },
                    ),
                    if (onRemoveFromQueue != null)
                      FTile(
                        key: const Key('track_action_remove_queue'),
                        prefix: Icon(
                          FLucideIcons.trash2,
                          size: 18,
                          color: colors.destructive,
                        ),
                        title: Text(
                          'Remove from Queue',
                          style: TextStyle(color: colors.destructive),
                        ),
                        onPress: () {
                          Navigator.of(sheetContext).pop();
                          onRemoveFromQueue();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PrimaryActionPill extends StatelessWidget {
  const _PrimaryActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return FTappable(
      onPress: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: colors.secondary.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: colors.foreground),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showAddToPlaylistPicker(
  BuildContext context, {
  required PlayerController controller,
  required Track track,
}) {
  final newPlaylistCtrl = TextEditingController();
  return showFSheet<void>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: 0.68,
    builder: (pickerCtx) {
      final colors = pickerCtx.theme.colors;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Add to Playlist',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FTextField(
                      key: const Key('inline_new_playlist_field'),
                      control: FTextFieldControl.managed(
                        controller: newPlaylistCtrl,
                      ),
                      hint: 'New playlist name…',
                    ),
                  ),
                  const SizedBox(width: 8),
                  FButton(
                    key: const Key('inline_new_playlist_create_btn'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () async {
                      final name = newPlaylistCtrl.text.trim();
                      if (name.isEmpty) return;
                      final created = await controller.createPlaylist(name);
                      await controller.addTracksToPlaylist(created.id, [track]);
                      if (pickerCtx.mounted) {
                        Navigator.of(pickerCtx).pop();
                      }
                    },
                    child: const Text('Create'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (controller.playlists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No playlists yet. Create one above.',
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.mutedForeground,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: controller.playlists.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, idx) {
                      final pl = controller.playlists[idx];
                      return FTile(
                        prefix: const Icon(FLucideIcons.listMusic, size: 17),
                        title: Text(pl.name),
                        subtitle: Text('${pl.tracks.length} tracks'),
                        onPress: () async {
                          await controller.addTracksToPlaylist(pl.id, [track]);
                          if (pickerCtx.mounted) {
                            Navigator.of(pickerCtx).pop();
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  ).whenComplete(newPlaylistCtrl.dispose);
}

/// Opens a sheet listing all qualities provided by [track]'s plugin so the user
/// can download in their chosen format/bitrate.
Future<void> showDownloadQualitySheet({
  required BuildContext context,
  required PlayerController controller,
  required Track track,
}) {
  return showFSheet<void>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: 0.6,
    builder: (sheetContext) {
      final colors = sheetContext.theme.colors;
      return FutureBuilder<List<ResolvedStream>>(
        future: controller.listTrackQualities(track),
        builder: (ctx, snapshot) {
          final loaded = snapshot.data;
          final options = (loaded != null && loaded.isNotEmpty)
              ? loaded
              : [
                  for (final q in const [
                    AudioQuality.lossless,
                    AudioQuality.high,
                    AudioQuality.medium,
                    AudioQuality.low,
                  ])
                    ResolvedStream(url: Uri.parse('about:blank'), quality: q),
                ];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Download Quality',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${track.title} • ${track.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: FCircularProgress()),
                    )
                  else
                    Flexible(
                      child: SingleChildScrollView(
                        child: FTileGroup(
                          children: [
                            for (final opt in options)
                              FTile(
                                key: Key(
                                  'download_quality_${opt.quality.name}',
                                ),
                                prefix: const Icon(
                                  FLucideIcons.download,
                                  size: 16,
                                ),
                                title: Text(opt.quality.name.toUpperCase()),
                                subtitle: Text(_formatStreamLabel(opt)),
                                onPress: () {
                                  Navigator.of(sheetContext).pop();
                                  unawaited(
                                    controller.downloadTrack(
                                      track,
                                      quality: opt.quality,
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

String _formatStreamLabel(ResolvedStream stream) {
  final parts = <String>[];
  if (stream.codec != null && stream.codec!.isNotEmpty) {
    parts.add(stream.codec!.toUpperCase());
  }
  if (stream.bitrateKbps != null && stream.bitrateKbps! > 0) {
    parts.add('${stream.bitrateKbps} kbps');
  }
  if (stream.sampleRateHz != null && stream.sampleRateHz! > 0) {
    final khz = stream.sampleRateHz! / 1000;
    parts.add('${khz == khz.roundToDouble() ? khz.toInt() : khz} kHz');
  }
  return parts.isEmpty ? 'Default plugin stream' : parts.join(' • ');
}
