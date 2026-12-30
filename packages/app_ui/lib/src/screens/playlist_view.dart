import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show AlertDialog, showDialog;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/save_offline_button.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Playlist detail view: play/shuffle, ordered track list with reorder,
/// remove-with-undo, rename, and delete.
class PlaylistView extends StatefulWidget {
  const PlaylistView({
    required this.controller,
    required this.playlistId,
    this.onRenameRequested,
    this.onDeleteConfirmed,
    super.key,
  });

  final PlayerController controller;
  final String playlistId;
  final VoidCallback? onRenameRequested;
  final VoidCallback? onDeleteConfirmed;

  @override
  State<PlaylistView> createState() => _PlaylistViewState();
}

class _PlaylistViewState extends State<PlaylistView> {
  bool _editMode = false;
  ({Track track, int index})? _pendingRemoved;
  Timer? _undoTimer;

  PlayerController get controller => widget.controller;

  Playlist? get _currentPlaylist {
    for (final p in controller.playlists) {
      if (p.id == widget.playlistId) {
        return p;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void didUpdateWidget(PlaylistView oldWidget) {
    super.didUpdateWidget(oldWidget);
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  void _removeTrackWithUndo(int index, Track item) {
    _undoTimer?.cancel();
    unawaited(controller.removeTrackFromPlaylist(widget.playlistId, item.id));
    setState(() => _pendingRemoved = (track: item, index: index));
    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _pendingRemoved = null);
      }
    });
  }

  void _undoTrackRemoval() {
    final removed = _pendingRemoved;
    if (removed == null) return;
    _undoTimer?.cancel();
    unawaited(
      controller.addTracksToPlaylist(widget.playlistId, [removed.track]),
    );
    final lastIndex = _currentPlaylist?.tracks.length ?? 0;
    final targetIndex = removed.index.clamp(0, lastIndex);
    if (lastIndex != targetIndex) {
      unawaited(
        controller.reorderPlaylistTrack(
          widget.playlistId,
          lastIndex,
          targetIndex,
        ),
      );
    }
    setState(() => _pendingRemoved = null);
  }

  Future<void> _showRenameDialog() async {
    final currentName = _currentPlaylist?.name ?? '';
    final textController = TextEditingController(text: currentName);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Playlist'),
        content: FTextField(
          control: FTextFieldControl.managed(controller: textController),
          autofocus: true,
          label: const Text('Name'),
        ),
        actions: [
          FButton(
            variant: FButtonVariant.ghost,
            onPress: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FButton(
            onPress: () => Navigator.pop(context, textController.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    textController.dispose();
    if (result != null && result.isNotEmpty && result != currentName) {
      unawaited(widget.controller.renamePlaylist(widget.playlistId, result));
      widget.onRenameRequested?.call();
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Playlist'),
        content: Text(
          'Delete "${_currentPlaylist?.name}"? This cannot be undone.',
        ),
        actions: [
          FButton(
            variant: FButtonVariant.ghost,
            onPress: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FButton(
            onPress: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      unawaited(controller.deletePlaylist(widget.playlistId));
      widget.onDeleteConfirmed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.libraryListenable,
        controller.trackListenable,
      ]),
      builder: (context, _) {
        Playlist? latestFound;
        for (final pl in controller.playlists) {
          if (pl.id == widget.playlistId) {
            latestFound = pl;
            break;
          }
        }
        return FScaffold(
          header: FHeader.nested(
            title: const Text('Playlist'),
            prefixes: [
              FHeaderAction.back(
                onPress: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          child: latestFound == null
              ? const Center(child: FCircularProgress())
              : _buildContent(
                  context,
                  latestFound,
                  context.theme.colors,
                  latestFound.tracks.isEmpty,
                ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    Playlist playlist,
    dynamic colors,
    bool isEmpty,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1440),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              sliver: SliverList.list(
                children: [
                  _playlistHeader(context, playlist, colors),
                  const SizedBox(height: 16),
                  if (isEmpty) _emptyState(context, colors),
                  if (!isEmpty) ...[
                    _trackList(context, playlist.tracks, colors),
                  ],
                  if (_pendingRemoved != null) ...[
                    const SizedBox(height: 8),
                    FCard(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Removed ${_pendingRemoved!.track.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FButton(
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              onPress: _undoTrackRemoval,
                              child: const Text('Undo'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _playlistHeader(
    BuildContext context,
    Playlist playlist,
    dynamic colors,
  ) {
    return GlassSurface(
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${playlist.length} ${playlist.length == 1 ? 'track' : 'tracks'}',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  FButton.icon(
                    key: const Key('playlist_play_button'),
                    variant: FButtonVariant.primary,
                    size: FButtonSizeVariant.sm,
                    onPress: playlist.tracks.isNotEmpty
                        ? () {
                            controller.logger.info(
                              'Playlist: play "${playlist.name}"',
                            );
                            controller.playPlaylist(playlist.id);
                          }
                        : null,
                    child: const Text('Play'),
                  ),
                  FButton.icon(
                    key: const Key('playlist_shuffle_button'),
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    onPress: playlist.tracks.isNotEmpty
                        ? () {
                            controller.logger.info(
                              'Playlist: shuffle "${playlist.name}"',
                            );
                            if (!controller.shuffleEnabled) {
                              controller.toggleShuffle();
                            }
                            controller.playPlaylist(playlist.id);
                          }
                        : null,
                    child: const Text('Shuffle'),
                  ),
                  SaveOfflineBatchButton(
                    buttonKey: const Key('playlist_download_all_btn'),
                    controller: controller,
                    tracks: playlist.tracks,
                  ),
                  if (_editMode)
                    FButton.icon(
                      key: const Key('playlist_rename_button'),
                      variant: FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: _showRenameDialog,
                      child: const Text('Rename'),
                    ),
                  if (_editMode)
                    FButton.icon(
                      key: const Key('playlist_delete_button'),
                      variant: FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: _confirmDelete,
                      child: const Text('Delete'),
                    ),
                  FButton.icon(
                    key: const Key('playlist_edit_button'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () => setState(() => _editMode = !_editMode),
                    child: Icon(
                      _editMode ? FLucideIcons.x : FLucideIcons.edit2,
                      size: 16,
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

  Widget _emptyState(BuildContext context, dynamic colors) {
    return FCard(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(FLucideIcons.music2, size: 48, color: colors.mutedForeground),
            const SizedBox(height: 12),
            const Text(
              'Empty playlist',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Add tracks from your library to get started.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.mutedForeground, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trackList(BuildContext context, List<Track> tracks, dynamic colors) {
    final currentId = controller.currentTrack?.id;
    final accent = controller.activeAccentColor(colors.primary);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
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
              style: TextStyle(fontSize: 12, color: colors.mutedForeground),
            ),
            prefix: TrackArtwork(
              uri: controller.resolvedArtworkUri(track),
              thumbnailUri: controller.resolvedThumbnailUri(track),
              size: 42,
              borderRadius: 6,
              icon: isCurrent ? FLucideIcons.volume2 : FLucideIcons.music,
              active: isCurrent,
              colorSeed: track.album ?? track.artist,
            ),
            details: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_format(track.duration)),
                const SizedBox(width: 4),
                if (_editMode) ...[
                  FButton.icon(
                    key: Key('playlist_remove_$index'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () => _removeTrackWithUndo(index, track),
                    child: const Icon(FLucideIcons.x, size: 14),
                  ),
                ],
              ],
            ),
            onPress: () => controller.playTracks(tracks, startIndex: index),
          ),
        );
      },
    );
  }

  String _format(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
