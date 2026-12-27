import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A context menu positioned at [offset] (global coordinates), opened on
/// right-click/secondary press of a track row.
///
/// Parity with Metrolist's `ItemContextMenu.kt` / `SongContextMenu.kt`: play,
/// play next, add to queue, start radio, go to album/artist, sleep timer,
/// don't recommend, and remove-from-queue actions.
class ItemContextMenu extends StatefulWidget {
  /// Show the menu at [offset] (global coordinates) and return the result.
  static Future<T?> show<T>({
    required BuildContext context,
    required Offset offset,
    required PlayerController controller,
    required Track track,
    VoidCallback? onRemoveFromQueue,
    VoidCallback? onMoveToNextInQueue,
    void Function(String albumTitle, List<Track> tracks)? onOpenAlbum,
  }) {
    return _showOverlay<T>(
      context: context,
      offset: offset,
      controller: controller,
      track: track,
      onRemoveFromQueue: onRemoveFromQueue,
      onMoveToNextInQueue: onMoveToNextInQueue,
      onOpenAlbum: onOpenAlbum,
    );
  }

  const ItemContextMenu({
    super.key,
    required this.controller,
    required this.track,
    required this.offset,
    this.onRemoveFromQueue,
    this.onMoveToNextInQueue,
    this.onOpenAlbum,
  });

  final PlayerController controller;
  final Track track;
  final Offset offset;
  final VoidCallback? onRemoveFromQueue;
  final VoidCallback? onMoveToNextInQueue;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<ItemContextMenu> createState() => _ItemContextMenuState();
}

class _ItemContextMenuState extends State<ItemContextMenu> {
  OverlayEntry? _entry;

  @override
  void initState() {
    super.initState();
    _insert();
  }

  void _insert() {
    final overlay = Overlay.of(context);
    _entry = OverlayEntry(
      builder: (context) => _ItemContextMenuOverlay(
        controller: widget.controller,
        track: widget.track,
        offset: widget.offset,
        onRemoveFromQueue: widget.onRemoveFromQueue,
        onMoveToNextInQueue: widget.onMoveToNextInQueue,
        onOpenAlbum: widget.onOpenAlbum,
        onDismiss: _dismiss,
      ),
    );
    overlay.insert(_entry!);
  }

  void _dismiss([Object? result]) {
    _entry?.remove();
    _entry = null;
    if (mounted) Navigator.of(context, rootNavigator: true).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    // The widget itself renders nothing; the overlay entry paints the menu.
    return const SizedBox.shrink();
  }

  @override
  void dispose() {
    _entry?.remove();
    super.dispose();
  }
}

/// Shows the context menu as an overlay entry positioned at [offset].
Future<T?> _showOverlay<T>({
  required BuildContext context,
  required Offset offset,
  required PlayerController controller,
  required Track track,
  VoidCallback? onRemoveFromQueue,
  VoidCallback? onMoveToNextInQueue,
  void Function(String albumTitle, List<Track> tracks)? onOpenAlbum,
}) {
  final completer = Completer<Object?>();
  OverlayEntry? entry;
  entry = OverlayEntry(
    builder: (context) => _ItemContextMenuOverlay(
      controller: controller,
      track: track,
      offset: offset,
      onRemoveFromQueue: onRemoveFromQueue,
      onMoveToNextInQueue: onMoveToNextInQueue,
      onOpenAlbum: onOpenAlbum,
      onDismiss: (result) {
        entry?.remove();
        completer.complete(result);
      },
    ),
  );
  Overlay.of(context).insert(entry);
  return completer.future as Future<T?>;
}

/// The painted context menu. Positioned absolutely at [offset]; tapping outside
/// dismisses it.
class _ItemContextMenuOverlay extends StatelessWidget {
  const _ItemContextMenuOverlay({
    required this.controller,
    required this.track,
    required this.offset,
    this.onRemoveFromQueue,
    this.onMoveToNextInQueue,
    this.onOpenAlbum,
    required this.onDismiss,
  });

  final PlayerController controller;
  final Track track;
  final Offset offset;
  final VoidCallback? onRemoveFromQueue;
  final VoidCallback? onMoveToNextInQueue;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;
  final void Function(Object?) onDismiss;

  bool get _hasAlbum {
    final name = track.album?.trim();
    return name != null && name.isNotEmpty;
  }

  String _primaryArtist() {
    final parsed = MultiArtistParser.parse(MetadataCleaner.clean(track.artist));
    return parsed.firstOrNull ?? MetadataCleaner.clean(track.artist);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final primaryArtist = _primaryArtist();
    final albumName = track.album?.trim();

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onDismiss(null),
        child: Stack(
          children: [
            Positioned(
              left: offset.dx.clamp(0.0, double.infinity),
              top: offset.dy.clamp(0.0, double.infinity),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
                child: GlassSurface(
                  key: const Key('item_context_menu'),
                  borderRadius: BorderRadius.circular(10),
                  opacity: 0.94,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Track header row.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                        child: Row(
                          children: [
                            TrackArtwork(
                              uri: controller.resolvedArtworkUri(track),
                              thumbnailUri: controller.resolvedThumbnailUri(
                                track,
                              ),
                              size: 40,
                              borderRadius: 8,
                              icon: FLucideIcons.disc3,
                              colorSeed: track.album ?? track.artist,
                            ),
                            const SizedBox(width: 10),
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
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    primaryArtist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                  if (_hasAlbum && albumName != null) ...[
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
                      ),
                      FDivider(),
                      FTileGroup(
                        children: [
                          if (onMoveToNextInQueue != null)
                            FTile(
                              key: const Key('item_menu_move_next'),
                              prefix: const Icon(
                                FLucideIcons.arrowUpToLine,
                                size: 16,
                              ),
                              title: const Text('Move to Play Next'),
                              onPress: () {
                                onDismiss(null);
                                onMoveToNextInQueue!();
                              },
                            )
                          else
                            FTile(
                              key: const Key('item_menu_play_next'),
                              prefix: const Icon(
                                FLucideIcons.listStart,
                                size: 16,
                              ),
                              title: const Text('Play Next'),
                              onPress: () {
                                onDismiss(null);
                                controller.playNext(track);
                              },
                            ),
                          FTile(
                            key: const Key('item_menu_add_queue'),
                            prefix: const Icon(FLucideIcons.listPlus, size: 16),
                            title: const Text('Add to Queue'),
                            onPress: () {
                              onDismiss(null);
                              controller.addToQueue(track);
                            },
                          ),
                          if (track.sourceId != 'local' && !track.isLiveStream)
                            FTile(
                              key: const Key('item_menu_download_track'),
                              prefix: Icon(
                                controller.isTrackDownloaded(track.id)
                                    ? FLucideIcons.circleCheck
                                    : FLucideIcons.download,
                                size: 16,
                              ),
                              title: Text(
                                controller.isTrackDownloaded(track.id)
                                    ? 'Saved Offline'
                                    : 'Save Offline',
                              ),
                              onPress: controller.isTrackDownloaded(track.id)
                                  ? null
                                  : () {
                                      onDismiss(null);
                                      unawaited(
                                        controller.downloadTrack(track),
                                      );
                                    },
                            ),
                          FTile(
                            key: const Key('item_menu_start_radio'),
                            prefix: const Icon(FLucideIcons.radio, size: 16),
                            title: const Text('Start Radio'),
                            subtitle: const Text(
                              'Keep current playback if active',
                            ),
                            onPress: () {
                              onDismiss(null);
                              unawaited(controller.startRadio(seed: track));
                            },
                          ),
                          if (_hasAlbum &&
                              albumName != null &&
                              onOpenAlbum != null)
                            FTile(
                              key: const Key('item_menu_go_album'),
                              prefix: const Icon(FLucideIcons.disc3, size: 16),
                              title: const Text('Go to Album'),
                              subtitle: Text(albumName),
                              onPress: () {
                                final openAlbumCb = onOpenAlbum;
                                onDismiss(null);
                                controller.logger.info(
                                  'Navigation: opened album "$albumName"',
                                );
                                final albumTracks = controller.tracksForAlbum(
                                  albumName,
                                );
                                openAlbumCb!(
                                  albumName,
                                  albumTracks.isEmpty ? [track] : albumTracks,
                                );
                              },
                            ),
                          FTile(
                            key: const Key('item_menu_go_artist'),
                            prefix: const Icon(
                              FLucideIcons.userRound,
                              size: 16,
                            ),
                            title: const Text('Go to Artist'),
                            subtitle: Text(primaryArtist),
                            onPress: () {
                              onDismiss(null);
                              controller.logger.info(
                                'Navigation: opened artist "$primaryArtist"',
                              );
                              final artistTracks = controller.tracksForArtist(
                                primaryArtist,
                              );
                              unawaited(
                                Navigator.of(context).push(
                                  PageRouteBuilder<void>(
                                    pageBuilder: (_, _, _) => ArtistView(
                                      artistName: primaryArtist,
                                      tracks: artistTracks.isEmpty
                                          ? [track]
                                          : artistTracks,
                                      controller: controller,
                                      onOpenAlbum: onOpenAlbum,
                                    ),
                                    transitionsBuilder:
                                        (_, animation, _, child) =>
                                            FadeTransition(
                                              opacity: animation,
                                              child: child,
                                            ),
                                  ),
                                ),
                              );
                            },
                          ),
                          FTile(
                            key: const Key('item_menu_sleep'),
                            prefix: const Icon(FLucideIcons.clock, size: 16),
                            title: const Text('Sleep Timer'),
                            onPress: () {
                              onDismiss(null);
                              showFSheet<void>(
                                context: context,
                                side: FLayout.btt,
                                builder: (sleepCtx) => Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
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
                                        key: const Key('item_sleep_15m'),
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
                                        key: const Key('item_sleep_30m'),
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
                                        key: const Key('item_sleep_eot'),
                                        variant: FButtonVariant.outline,
                                        onPress: () {
                                          controller
                                              .startEndOfTrackSleepTimer();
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
                            key: const Key('item_menu_dont_recommend'),
                            prefix: const Icon(
                              FLucideIcons.thumbsDown,
                              size: 16,
                            ),
                            title: const Text("Don't Recommend"),
                            onPress: () {
                              onDismiss(null);
                              controller.dontRecommendTrack(track);
                            },
                          ),
                          if (onRemoveFromQueue != null)
                            FTile(
                              key: const Key('item_menu_remove_queue'),
                              prefix: Icon(
                                FLucideIcons.trash2,
                                size: 16,
                                color: colors.destructive,
                              ),
                              title: Text(
                                'Remove from Queue',
                                style: TextStyle(color: colors.destructive),
                              ),
                              onPress: () {
                                onDismiss(null);
                                onRemoveFromQueue!();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
