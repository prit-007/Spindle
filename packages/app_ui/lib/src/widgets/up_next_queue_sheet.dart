import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Opens the live-reactive Up Next queue modal sheet with consolidated header
/// actions, collapsible AI suggestions, pinned Now Playing anchor, swipe-to-remove
/// with Undo, and gesture-safe drag handles.
Future<void> showUpNextQueueSheet({
  required BuildContext context,
  required PlayerController controller,
  void Function(String albumTitle, List<Track> tracks)? onOpenAlbum,
}) {
  return showFSheet<void>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: 0.86,
    builder: (ctx) =>
        _UpNextQueueSheet(controller: controller, onOpenAlbum: onOpenAlbum),
  );
}

/// Shared full queue body reused between Mobile Now Playing's Queue sheet and
/// DesktopInspector's Up Next tab.
class UpNextQueueBody extends StatelessWidget {
  const UpNextQueueBody({
    required this.controller,
    this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  Widget build(BuildContext context) {
    return _UpNextQueueSheet(
      controller: controller,
      onOpenAlbum: onOpenAlbum,
      embedded: true,
    );
  }
}

/// Opens the lightweight MiniPlayer Up Next sheet (Mobile < 840dp): shows at
/// most the next 10 upcoming tracks, reorder handles, and an "Open full queue"
/// action without duplicating full queue controls.
Future<void> showQuickUpNextSheet({
  required BuildContext context,
  required PlayerController controller,
  VoidCallback? onOpenFullQueue,
}) {
  return showFSheet<void>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: 0.72,
    builder: (ctx) => _QuickUpNextSheet(
      controller: controller,
      onOpenFullQueue: onOpenFullQueue,
    ),
  );
}

class _UpNextQueueSheet extends StatefulWidget {
  const _UpNextQueueSheet({
    required this.controller,
    this.onOpenAlbum,
    this.embedded = false,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;
  final bool embedded;

  @override
  State<_UpNextQueueSheet> createState() => _UpNextQueueSheetState();
}

class _UpNextQueueSheetState extends State<_UpNextQueueSheet> {
  bool _showAiSuggestions = false;
  bool _loadingAi = false;
  bool _showHistory = false;
  List<({Track track, double matchScore})> _suggestions = const [];
  Track? _lastRemovedTrack;
  int? _lastRemovedIndex;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSuggestions() async {
    setState(() => _loadingAi = true);
    final res = await widget.controller.suggestBetterPlaylistTracks(
      widget.controller.queue.tracks,
      limit: 4,
    );
    if (!mounted) return;
    setState(() {
      _suggestions = res.suggestions;
      _loadingAi = false;
    });
  }

  void _toggleAiSuggestions() {
    final next = !_showAiSuggestions;
    setState(() => _showAiSuggestions = next);
    if (next) {
      unawaited(_loadSuggestions());
    }
  }

  void _removeWithUndo(int index, Track track) {
    _undoTimer?.cancel();
    setState(() {
      _lastRemovedTrack = track;
      _lastRemovedIndex = index;
    });
    widget.controller.logger.info('Queue: removed track "${track.title}"');
    widget.controller.removeFromQueue(index);
    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _lastRemovedTrack = null;
          _lastRemovedIndex = null;
        });
      }
    });
  }

  String _formatRemaining(Duration total) {
    final mins = total.inMinutes;
    if (mins < 60) return '${mins}m';
    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return '${hrs}h ${rem}m';
  }

  String _formatEndTime(Duration remaining) {
    final end = DateTime.now().add(remaining);
    final hh = end.hour.toString().padLeft(2, '0');
    final mm = end.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _cleanSubtitle(String title, String artist, Duration duration) {
    var cleanArtist = MultiArtistParser.normalizeDisplay(
      MetadataCleaner.clean(artist),
    );
    final cleanTitle = MetadataCleaner.clean(title);
    final prefix = '$cleanTitle - ';
    if (cleanArtist.toLowerCase().startsWith(prefix.toLowerCase())) {
      cleanArtist = cleanArtist.substring(prefix.length).trim();
    }
    final secs = duration.inSeconds;
    final durText = secs > 0
        ? '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}'
        : '';
    return durText.isEmpty ? cleanArtist : '$cleanArtist • $durText';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return ListenableBuilder(
      listenable: widget.controller.queueListenable,
      builder: (context, _) {
        final snapshot = widget.controller.queue;
        final tracks = snapshot.tracks;
        final currentIndex = snapshot.currentIndex;
        final currentTrack = widget.controller.currentTrack;

        final upNextCount = currentIndex >= 0 && currentIndex < tracks.length
            ? (tracks.length - currentIndex - 1)
            : 0;

        final remainingDuration = tracks
            .skip((currentIndex + 1).clamp(0, tracks.length))
            .fold<Duration>(Duration.zero, (acc, t) => acc + t.duration);

        final body = SafeArea(
          top: false,
          bottom: !widget.embedded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.embedded)
                // Drag Handle
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.mutedForeground.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),

              // Compact 2-Row Studio Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Up Next',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            upNextCount == 0
                                ? 'End of queue'
                                : '$upNextCount left • ${_formatRemaining(remainingDuration)} • Finishes at ${_formatEndTime(remainingDuration)}',
                            key: const Key('queue_finish_time_header'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.mutedForeground,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    FButton.icon(
                      key: const Key('queue_save_as_playlist_btn'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: tracks.isEmpty
                          ? null
                          : () async {
                              HapticFeedback.selectionClick();
                              final seedTitle =
                                  currentTrack?.title ?? tracks.first.title;
                              final created = await widget.controller
                                  .createPlaylist('Queue • $seedTitle');
                              await widget.controller.addTracksToPlaylist(
                                created.id,
                                tracks,
                              );
                            },
                      child: const Icon(FLucideIcons.listPlus, size: 16),
                    ),
                    const SizedBox(width: 4),
                    FButton.icon(
                      key: const Key('queue_lock_button'),
                      variant: widget.controller.isQueueLocked
                          ? FButtonVariant.primary
                          : FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () {
                        HapticFeedback.selectionClick();
                        widget.controller.logger.info(
                          'Queue: lock ${widget.controller.isQueueLocked ? 'off' : 'on'}',
                        );
                        widget.controller.toggleQueueLock();
                      },
                      child: Icon(
                        widget.controller.isQueueLocked
                            ? FLucideIcons.lock
                            : FLucideIcons.lockOpen,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 4),
                    FButton(
                      key: const Key('suggest_better_songs_btn'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: _showAiSuggestions
                          ? FButtonVariant.primary
                          : FButtonVariant.secondary,
                      onPress: _toggleAiSuggestions,
                      prefix: const Icon(FLucideIcons.sparkles, size: 13),
                      child: const Text('AI Picks'),
                    ),
                    const SizedBox(width: 4),
                    FPopoverMenu(
                      key: const Key('queue_actions_menu_btn'),
                      menuAnchor: Alignment.topRight,
                      childAnchor: Alignment.bottomRight,
                      menu: [
                        FItemGroup(
                          children: [
                            FItem(
                              key: const Key('queue_shuffle_upcoming_btn'),
                              prefix: const Icon(
                                FLucideIcons.shuffle,
                                size: 16,
                              ),
                              title: const Text('Shuffle Up Next'),
                              onPress: () {
                                HapticFeedback.selectionClick();
                                widget.controller.logger.info(
                                  'Queue: shuffled',
                                );
                                widget.controller.shuffleUpcoming();
                              },
                            ),
                            FItem(
                              key: const Key('smooth_sequence_queue_button'),
                              prefix: const Icon(
                                FLucideIcons.wandSparkles,
                                size: 16,
                              ),
                              title: const Text('Smooth Sequence (AI)'),
                              onPress: () {
                                HapticFeedback.selectionClick();
                                unawaited(
                                  widget.controller.smoothSequenceQueue(),
                                );
                              },
                            ),
                            FItem(
                              key: const Key('queue_save_playlist_btn'),
                              prefix: const Icon(
                                FLucideIcons.listPlus,
                                size: 16,
                              ),
                              title: const Text('Save Queue as Playlist'),
                              onPress: () {
                                HapticFeedback.selectionClick();
                                final name =
                                    'Queue Mix ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';
                                widget.controller.logger.info(
                                  'Queue: saved as playlist "$name"',
                                );
                                unawaited(
                                  widget.controller.saveQueueAsPlaylist(name),
                                );
                              },
                            ),
                            FItem(
                              key: const Key('queue_clear_upcoming_btn'),
                              prefix: Icon(
                                FLucideIcons.trash2,
                                size: 16,
                                color: colors.destructive,
                              ),
                              title: Text(
                                'Clear Up Next',
                                style: TextStyle(color: colors.destructive),
                              ),
                              onPress: () {
                                HapticFeedback.mediumImpact();
                                widget.controller.logger.info('Queue: cleared');
                                widget.controller.clearUpcoming();
                              },
                            ),
                          ],
                        ),
                      ],
                      builder: (context, menuController, _) => FButton.icon(
                        variant: FButtonVariant.ghost,
                        size: FButtonSizeVariant.xs,
                        onPress: menuController.toggle,
                        child: const Icon(
                          FLucideIcons.ellipsisVertical,
                          size: 18,
                        ),
                      ),
                    ),
                    FButton.icon(
                      key: const Key('close_bottom_sheet'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => Navigator.of(context).pop(),
                      child: const Icon(FLucideIcons.x, size: 18),
                    ),
                  ],
                ),
              ),

              // Collapsible AI Co-Pilot Suggestions Drawer
              if (_showAiSuggestions)
                Container(
                  key: const Key('queue_ai_copilot_drawer'),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.secondary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'SUGGESTED FOR THIS VIBE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: colors.primary,
                            ),
                          ),
                          GestureDetector(
                            onTap: _loadingAi ? null : _loadSuggestions,
                            child: Icon(
                              FLucideIcons.refreshCw,
                              size: 13,
                              color: colors.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_loadingAi)
                        Text(
                          'Analyzing taste & vibe…',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.mutedForeground,
                          ),
                        )
                      else if (_suggestions.isEmpty)
                        Text(
                          'Play a few more tracks so the local AI can learn your session vibe.',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.mutedForeground,
                          ),
                        )
                      else
                        for (final s in _suggestions)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                TrackArtwork(
                                  uri: widget.controller.resolvedArtworkUri(
                                    s.track,
                                  ),
                                  thumbnailUri: widget.controller
                                      .resolvedThumbnailUri(s.track),
                                  size: 36,
                                  borderRadius: 8,
                                  colorSeed: s.track.album ?? s.track.artist,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        MetadataCleaner.clean(s.track.title),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${MultiArtistParser.normalizeDisplay(MetadataCleaner.clean(s.track.artist))} • ${(s.matchScore * 100).round()}% match',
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
                                FButton(
                                  size: FButtonSizeVariant.xs,
                                  mainAxisSize: MainAxisSize.min,
                                  variant: FButtonVariant.outline,
                                  onPress: () {
                                    HapticFeedback.lightImpact();
                                    widget.controller.playNext(s.track);
                                    setState(() {
                                      _suggestions = _suggestions
                                          .where(
                                            (x) => x.track.id != s.track.id,
                                          )
                                          .toList();
                                    });
                                  },
                                  prefix: const Icon(
                                    FLucideIcons.plus,
                                    size: 13,
                                  ),
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),

              // Undo Banner after Swipe-Delete / Remove
              if (_lastRemovedTrack != null)
                Container(
                  key: const Key('queue_undo_bar'),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.muted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Removed "${MetadataCleaner.clean(_lastRemovedTrack!.title)}"',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      FButton(
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.ghost,
                        onPress: () {
                          final track = _lastRemovedTrack!;
                          final idx = _lastRemovedIndex ?? tracks.length;
                          _undoTimer?.cancel();
                          setState(() {
                            _lastRemovedTrack = null;
                            _lastRemovedIndex = null;
                          });
                          widget.controller.insertIntoQueue(idx, track);
                        },
                        prefix: const Icon(FLucideIcons.undo2, size: 14),
                        child: const Text('Undo'),
                      ),
                    ],
                  ),
                ),

              // Collapsed History Toggle when currentIndex > 0
              if (currentIndex > 0) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FButton(
                      key: const Key('queue_history_toggle'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      prefix: Icon(
                        _showHistory
                            ? FLucideIcons.chevronUp
                            : FLucideIcons.history,
                        size: 13,
                      ),
                      onPress: () =>
                          setState(() => _showHistory = !_showHistory),
                      child: Text(
                        _showHistory
                            ? 'Hide $currentIndex Played'
                            : 'Show $currentIndex Played',
                      ),
                    ),
                  ),
                ),
                if (_showHistory)
                  for (var hi = 0; hi < currentIndex; hi++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: GestureDetector(
                        onTap: () => widget.controller.playAt(hi),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: colors.secondary.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            children: [
                              TrackArtwork(
                                uri: widget.controller.resolvedArtworkUri(
                                  tracks[hi],
                                ),
                                thumbnailUri: widget.controller
                                    .resolvedThumbnailUri(tracks[hi]),
                                size: 36,
                                borderRadius: 8,
                                colorSeed:
                                    tracks[hi].album ?? tracks[hi].artist,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  MetadataCleaner.clean(tracks[hi].title),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],

              // Pinned Now Playing Anchor (#1B1E26, 12px radius, mini-disc + 2px progress)
              if (currentTrack != null)
                Container(
                  key: const Key('queue_pinned_now_playing'),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  decoration: BoxDecoration(
                    color: colors.muted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 42,
                                height: 42,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    ClipOval(
                                      child: TrackArtwork(
                                        uri: widget.controller
                                            .resolvedArtworkUri(currentTrack),
                                        thumbnailUri: widget.controller
                                            .resolvedThumbnailUri(currentTrack),
                                        size: 42,
                                        borderRadius: 21,
                                        active: true,
                                        colorSeed:
                                            currentTrack.album ??
                                            currentTrack.artist,
                                      ),
                                    ),
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFF0A0B0E),
                                        border: Border.all(
                                          color: const Color(0x66FFFFFF),
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'NOW PLAYING',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        color: colors.primary,
                                      ),
                                    ),
                                    Text(
                                      MetadataCleaner.clean(currentTrack.title),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AudioEqualizerBars(
                                isPlaying: widget.controller.isPlaying,
                                color: colors.primary,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 2,
                          width: double.infinity,
                          child: ValueListenableBuilder<PlaybackSnapshot>(
                            valueListenable:
                                widget.controller.playbackListenable,
                            builder: (context, snap, _) {
                              final totalMs =
                                  currentTrack.duration.inMilliseconds;
                              final frac = totalMs > 0
                                  ? (snap.position.inMilliseconds / totalMs)
                                        .clamp(0.0, 1.0)
                                  : 0.0;
                              return ColoredBox(
                                color: colors.border.withValues(alpha: 0.45),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: frac,
                                  child: ColoredBox(color: colors.primary),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Virtualized, Gesture-Safe Reorderable Queue List
              Expanded(
                child: tracks.isEmpty
                    ? Center(
                        child: Text(
                          'Your queue is empty',
                          style: TextStyle(color: colors.mutedForeground),
                        ),
                      )
                    : ReorderableList(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        itemCount: tracks.length,
                        onReorderItem: (oldIndex, newIndex) {
                          HapticFeedback.selectionClick();
                          widget.controller.logger.info(
                            'Queue: reordered track "${tracks[oldIndex].title}"',
                          );
                          widget.controller.moveQueueItem(oldIndex, newIndex);
                        },
                        itemBuilder: (context, index) {
                          final track = tracks[index];
                          final isCurrent = index == currentIndex;
                          final albumName = track.album?.trim();
                          final hasAlbum =
                              albumName != null &&
                              albumName.isNotEmpty &&
                              widget.onOpenAlbum != null;
                          final primaryArtist =
                              MultiArtistParser.parse(
                                MetadataCleaner.clean(track.artist),
                              ).firstOrNull ??
                              MetadataCleaner.clean(track.artist);

                          return RepaintBoundary(
                            key: ValueKey(
                              'q_${track.sourceId}_${track.id}_$index',
                            ),
                            child: Dismissible(
                              key: ValueKey('dismiss_${track.id}_$index'),
                              direction: DismissDirection.horizontal,
                              dismissThresholds: const {
                                DismissDirection.startToEnd: 0.35,
                                DismissDirection.endToStart: 0.35,
                              },
                              confirmDismiss: (direction) async {
                                if (direction == DismissDirection.startToEnd) {
                                  HapticFeedback.selectionClick();
                                  final target = (currentIndex + 1).clamp(
                                    0,
                                    tracks.length - 1,
                                  );
                                  widget.controller.moveQueueItem(
                                    index,
                                    target,
                                  );
                                  return false;
                                }
                                return true;
                              },
                              onDismissed: (_) {
                                HapticFeedback.mediumImpact();
                                _removeWithUndo(index, track);
                              },
                              background: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.only(left: 18),
                                alignment: Alignment.centerLeft,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF142230),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  FLucideIcons.listPlus,
                                  size: 18,
                                  color: colors.primary,
                                ),
                              ),
                              secondaryBackground: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.only(right: 18),
                                alignment: Alignment.centerRight,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2A1519),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  FLucideIcons.trash2,
                                  size: 18,
                                  color: colors.destructive,
                                ),
                              ),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  widget.controller.logger.info(
                                    'Queue: jumped to track "${track.title}"',
                                  );
                                  widget.controller.playAt(index);
                                },
                                child: Container(
                                  height: 60,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    6,
                                    8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.secondary,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isCurrent
                                          ? colors.primary.withValues(
                                              alpha: 0.45,
                                            )
                                          : colors.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        child: Text(
                                          (index + 1).toString().padLeft(
                                            2,
                                            '0',
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isCurrent
                                                ? colors.primary
                                                : colors.mutedForeground,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      TrackArtwork(
                                        key: Key('queue_poster_$index'),
                                        uri: widget.controller
                                            .resolvedArtworkUri(track),
                                        thumbnailUri: widget.controller
                                            .resolvedThumbnailUri(track),
                                        size: 44,
                                        borderRadius: 8,
                                        active: isCurrent,
                                        colorSeed: track.album ?? track.artist,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              MetadataCleaner.clean(
                                                track.title,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: isCurrent
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isCurrent
                                                    ? colors.primary
                                                    : colors.foreground,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _cleanSubtitle(
                                                track.title,
                                                track.artist,
                                                track.duration,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: colors.mutedForeground,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // 2 Clean Targets: Overflow Menu + Explicit Drag Handle
                                      FPopoverMenu(
                                        menuAnchor: Alignment.topRight,
                                        childAnchor: Alignment.bottomRight,
                                        menu: [
                                          FItemGroup(
                                            children: [
                                              if (!isCurrent)
                                                FItem(
                                                  prefix: const Icon(
                                                    FLucideIcons.listPlus,
                                                    size: 16,
                                                  ),
                                                  title: const Text(
                                                    'Play Next',
                                                  ),
                                                  onPress: () {
                                                    final target =
                                                        (currentIndex + 1)
                                                            .clamp(
                                                              0,
                                                              tracks.length - 1,
                                                            );
                                                    widget.controller
                                                        .moveQueueItem(
                                                          index,
                                                          target,
                                                        );
                                                  },
                                                ),
                                              if (hasAlbum)
                                                FItem(
                                                  prefix: const Icon(
                                                    FLucideIcons.disc3,
                                                    size: 16,
                                                  ),
                                                  title: const Text(
                                                    'Go to Album',
                                                  ),
                                                  onPress: () {
                                                    Navigator.of(context).pop();
                                                    final albumTracks = widget
                                                        .controller
                                                        .tracksForAlbum(
                                                          albumName,
                                                        );
                                                    widget.onOpenAlbum!(
                                                      albumName,
                                                      albumTracks.isEmpty
                                                          ? [track]
                                                          : albumTracks,
                                                    );
                                                  },
                                                ),
                                              FItem(
                                                prefix: const Icon(
                                                  FLucideIcons.userRound,
                                                  size: 16,
                                                ),
                                                title: const Text(
                                                  'Go to Artist',
                                                ),
                                                onPress: () {
                                                  final nav = Navigator.of(
                                                    context,
                                                  );
                                                  nav.pop();
                                                  final artistTracks = widget
                                                      .controller
                                                      .tracksForArtist(
                                                        primaryArtist,
                                                      );
                                                  unawaited(
                                                    nav.push(
                                                      PageRouteBuilder<void>(
                                                        pageBuilder:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => ArtistView(
                                                              artistName:
                                                                  primaryArtist,
                                                              tracks:
                                                                  artistTracks
                                                                      .isEmpty
                                                                  ? [track]
                                                                  : artistTracks,
                                                              controller: widget
                                                                  .controller,
                                                              onOpenAlbum: widget
                                                                  .onOpenAlbum,
                                                            ),
                                                        transitionsBuilder:
                                                            (
                                                              _,
                                                              animation,
                                                              _,
                                                              child,
                                                            ) => FadeTransition(
                                                              opacity:
                                                                  animation,
                                                              child: child,
                                                            ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                              FItem(
                                                key: Key('remove_queue_$index'),
                                                prefix: Icon(
                                                  FLucideIcons.trash2,
                                                  size: 16,
                                                  color: colors.destructive,
                                                ),
                                                title: Text(
                                                  'Remove',
                                                  style: TextStyle(
                                                    color: colors.destructive,
                                                  ),
                                                ),
                                                onPress: () => _removeWithUndo(
                                                  index,
                                                  track,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        builder: (ctx, menuCtrl, _) =>
                                            FButton.icon(
                                              key: Key(
                                                'queue_item_more_$index',
                                              ),
                                              variant: FButtonVariant.ghost,
                                              size: FButtonSizeVariant.xs,
                                              onPress: menuCtrl.toggle,
                                              child: const Icon(
                                                FLucideIcons.ellipsisVertical,
                                                size: 16,
                                              ),
                                            ),
                                      ),
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 10,
                                          ),
                                          child: Icon(
                                            FLucideIcons.gripVertical,
                                            size: 18,
                                            color: colors.mutedForeground,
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
            ],
          ),
        );
        if (widget.embedded) return body;
        return Container(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: colors.border)),
          ),
          child: body,
        );
      },
    );
  }
}

class _QuickUpNextSheet extends StatelessWidget {
  const _QuickUpNextSheet({required this.controller, this.onOpenFullQueue});

  final PlayerController controller;
  final VoidCallback? onOpenFullQueue;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final tracks = controller.queue.tracks;
        final currentIndex = controller.queue.currentIndex;
        final int upcomingStart = currentIndex >= 0 ? currentIndex + 1 : 0;
        final upcoming = tracks
            .skip(upcomingStart)
            .take(10)
            .toList(growable: false);

        return Container(
          key: const Key('quick_up_next_sheet'),
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: colors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.mutedForeground.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Up Next',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FButton(
                        key: const Key('quick_up_next_open_full'),
                        size: FButtonSizeVariant.xs,
                        variant: FButtonVariant.secondary,
                        onPress: () {
                          Navigator.of(context).pop();
                          onOpenFullQueue?.call();
                        },
                        child: const Text('Open full queue'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: upcoming.isEmpty
                      ? Center(
                          child: Text(
                            'No upcoming tracks',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.mutedForeground,
                            ),
                          ),
                        )
                      : ReorderableList(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          itemCount: upcoming.length,
                          onReorderItem: (oldIdx, newIdx) {
                            controller.moveQueueItem(
                              upcomingStart + oldIdx,
                              upcomingStart + newIdx,
                            );
                          },
                          itemBuilder: (context, index) {
                            final track = upcoming[index];
                            final int queueIndex = upcomingStart + index;
                            return Padding(
                              key: ValueKey(
                                'quick_up_next_${track.id}_$queueIndex',
                              ),
                              padding: const EdgeInsets.only(bottom: 6),
                              child: FTile(
                                key: Key('quick_up_next_row_$index'),
                                prefix: TrackArtwork(
                                  uri: controller.resolvedArtworkUri(track),
                                  thumbnailUri: controller.resolvedThumbnailUri(
                                    track,
                                  ),
                                  size: 40,
                                  borderRadius: 8,
                                  colorSeed: track.album ?? track.artist,
                                ),
                                title: Text(
                                  MetadataCleaner.clean(track.title),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  MultiArtistParser.normalizeDisplay(
                                    MetadataCleaner.clean(track.artist),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                suffix: ReorderableDragStartListener(
                                  index: index,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                    child: Icon(
                                      FLucideIcons.gripVertical,
                                      size: 18,
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                ),
                                onPress: () {
                                  Navigator.of(context).pop();
                                  controller.playAt(queueIndex);
                                },
                              ),
                            );
                          },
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
