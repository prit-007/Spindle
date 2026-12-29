import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Physical CD-rack spine queue panel for Queue ON mode inside `NowPlayingView`.
class CdSpineQueuePanel extends StatefulWidget {
  const CdSpineQueuePanel({
    required this.controller,
    required this.accentColor,
    this.compact = false,
    super.key,
  });

  final PlayerController controller;
  final Color accentColor;
  final bool compact;

  @override
  State<CdSpineQueuePanel> createState() => _CdSpineQueuePanelState();
}

class _CdSpineQueuePanelState extends State<CdSpineQueuePanel> {
  ({Track track, int index})? _pendingRemoved;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  static String _fmtClock(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '~$hh:$mm';
  }

  static String _fmtDuration(Duration d) {
    final totalSec = d.inSeconds;
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static Color _spineTintFor(String seed) {
    final h = (seed.hashCode.abs() % 360).toDouble();
    return HSLColor.fromAHSL(1.0, h, 0.58, 0.56).toColor();
  }

  void _removeAt(int queueIndex, Track track) {
    _undoTimer?.cancel();
    widget.controller.removeFromQueue(queueIndex);
    setState(() => _pendingRemoved = (track: track, index: queueIndex));
    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _pendingRemoved = null);
    });
  }

  void _undoRemove() {
    final pending = _pendingRemoved;
    if (pending == null) return;
    _undoTimer?.cancel();
    widget.controller.addToQueue(pending.track);
    final lastIndex = widget.controller.queue.length - 1;
    final targetIndex = pending.index.clamp(0, lastIndex);
    if (lastIndex != targetIndex) {
      widget.controller.moveQueueItem(lastIndex, targetIndex);
    }
    setState(() => _pendingRemoved = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final controller = widget.controller;
    final itemExtent = widget.compact ? 56.0 : 64.0;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final tracks = controller.queue.tracks;
        final currentIndex = controller.queue.currentIndex;
        final int upcomingStart = (currentIndex + 1).clamp(0, tracks.length);
        final upcoming = tracks.sublist(upcomingStart);

        var remaining = Duration.zero;
        for (final t in upcoming) {
          remaining += t.duration;
        }

        // Precompute cumulative arrival times
        final now = DateTime.now();
        var cursor = now.add(
          controller.currentTrack?.duration ?? Duration.zero,
        );
        final arrivals = <DateTime>[];
        for (final t in upcoming) {
          arrivals.add(cursor);
          cursor = cursor.add(t.duration);
        }

        return Column(
          children: [
            // Header strip
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'UP NEXT • ${upcoming.length} CDs • ${remaining.inMinutes}m',
                      key: const Key('queue_finish_time_header'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ),
                  FButton.icon(
                    key: const Key('suggest_better_songs_btn'),
                    variant: FButtonVariant.ghost,
                    onPress: tracks.isNotEmpty
                        ? () => controller.suggestBetterPlaylistTracks(tracks)
                        : null,
                    child: const Icon(FLucideIcons.wandSparkles, size: 15),
                  ),
                  FButton.icon(
                    key: const Key('smooth_sequence_queue_button'),
                    variant: FButtonVariant.ghost,
                    onPress: upcoming.length > 1
                        ? controller.smoothSequenceQueue
                        : null,
                    child: const Icon(FLucideIcons.sparkles, size: 15),
                  ),
                  KeyedSubtree(
                    key: const Key('queue_shuffle_upcoming_btn'),
                    child: FButton.icon(
                      key: const Key('cd_queue_shuffle_btn'),
                      variant: FButtonVariant.ghost,
                      onPress: upcoming.length > 1
                          ? controller.toggleShuffle
                          : null,
                      child: const Icon(FLucideIcons.shuffle, size: 15),
                    ),
                  ),
                  KeyedSubtree(
                    key: const Key('queue_clear_upcoming_btn'),
                    child: FButton.icon(
                      key: const Key('cd_queue_clear_btn'),
                      variant: FButtonVariant.ghost,
                      onPress: upcoming.isNotEmpty
                          ? controller.clearUpcoming
                          : null,
                      child: const Icon(FLucideIcons.trash2, size: 15),
                    ),
                  ),
                  FButton.icon(
                    key: const Key('cd_queue_save_btn'),
                    variant: FButtonVariant.ghost,
                    onPress: tracks.isNotEmpty
                        ? () => controller.saveQueueAsPlaylist(
                            'Session ${now.month}/${now.day}',
                          )
                        : null,
                    child: const Icon(FLucideIcons.listPlus, size: 15),
                  ),
                ],
              ),
            ),

            if (_pendingRemoved != null)
              Padding(
                key: const Key('queue_undo_bar'),
                padding: const EdgeInsets.only(bottom: 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1E26),
                    border: Border.all(color: const Color(0xFF242832)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Removed "${_pendingRemoved!.track.title}"',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.foreground,
                            ),
                          ),
                        ),
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.secondary,
                          onPress: _undoRemove,
                          child: const Text('Undo'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            Expanded(
              child: upcoming.isEmpty
                  ? Center(
                      child: Text(
                        'No discs queued up next.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.mutedForeground,
                        ),
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final list = ReorderableList(
                          itemExtent: itemExtent,
                          itemCount: upcoming.length,
                          onReorderItem: (oldIdx, newIdx) {
                            HapticFeedback.selectionClick();
                            controller.moveQueueItem(
                              upcomingStart + oldIdx,
                              upcomingStart + newIdx,
                            );
                          },
                          itemBuilder: (context, idx) {
                            final track = upcoming[idx];
                            final globalIndex = upcomingStart + idx;
                            final spineTint = _spineTintFor(
                              track.album ?? track.title,
                            );
                            final arrival = arrivals[idx];

                            return _SwipeableSpineTile(
                              key: ValueKey(
                                'cd_spine_${track.id}_$globalIndex',
                              ),
                              track: track,
                              displayNumber: (globalIndex + 1)
                                  .toString()
                                  .padLeft(2, '0'),
                              spineTint: spineTint,
                              arrivalLabel: _fmtClock(arrival),
                              durationLabel: _fmtDuration(track.duration),
                              artworkUri: controller.resolvedArtworkUri(track),
                              thumbnailUri: controller.resolvedThumbnailUri(
                                track,
                              ),
                              reorderIndex: idx,
                              onTap: () => controller.playAt(globalIndex),
                              onPlayNext: () {
                                unawaited(HapticFeedback.selectionClick());
                                if (globalIndex > currentIndex + 1) {
                                  controller.moveQueueItem(
                                    globalIndex,
                                    currentIndex + 1,
                                  );
                                }
                              },
                              onRemove: () {
                                unawaited(HapticFeedback.mediumImpact());
                                _removeAt(globalIndex, track);
                              },
                            );
                          },
                        );
                        Widget widgetTree = list;
                        if (Overlay.maybeOf(context) == null) {
                          widgetTree = Overlay(
                            initialEntries: [
                              OverlayEntry(builder: (_) => list),
                            ],
                          );
                        }
                        if (Localizations.maybeLocaleOf(context) != null) {
                          return widgetTree;
                        }
                        return Localizations(
                          locale: const Locale('en'),
                          delegates: const [
                            DefaultWidgetsLocalizations.delegate,
                          ],
                          child: widgetTree,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SwipeableSpineTile extends StatefulWidget {
  const _SwipeableSpineTile({
    required this.track,
    required this.displayNumber,
    required this.spineTint,
    required this.arrivalLabel,
    required this.durationLabel,
    required this.artworkUri,
    required this.thumbnailUri,
    required this.reorderIndex,
    required this.onTap,
    required this.onPlayNext,
    required this.onRemove,
    super.key,
  });

  final Track track;
  final String displayNumber;
  final Color spineTint;
  final String arrivalLabel;
  final String durationLabel;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final int reorderIndex;
  final VoidCallback onTap;
  final VoidCallback onPlayNext;
  final VoidCallback onRemove;

  @override
  State<_SwipeableSpineTile> createState() => _SwipeableSpineTileState();
}

class _SwipeableSpineTileState extends State<_SwipeableSpineTile> {
  double _dragX = 0.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onHorizontalDragUpdate: (d) {
          setState(() {
            _dragX = (_dragX + d.delta.dx).clamp(-120.0, 120.0);
          });
        },
        onHorizontalDragEnd: (_) {
          if (_dragX >= 68) {
            widget.onPlayNext();
          } else if (_dragX <= -68) {
            widget.onRemove();
          }
          if (mounted) setState(() => _dragX = 0.0);
        },
        onHorizontalDragCancel: () => setState(() => _dragX = 0.0),
        onTap: widget.onTap,
        child: Stack(
          children: [
            if (_dragX != 0)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _dragX > 0
                        ? const Color(0xFF142230)
                        : const Color(0xFF2A1519),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Align(
                      alignment: _dragX > 0
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Text(
                        _dragX > 0 ? 'Play Next' : 'Remove',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.foreground,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(_dragX, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13151A),
                  border: Border.all(color: const Color(0xFF242832)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    // 4px album-tinted spine accent bar
                    Container(
                      width: 4,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: widget.spineTint,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 20,
                      child: Text(
                        widget.displayNumber,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                    TrackArtwork(
                      key: Key('queue_poster_${widget.reorderIndex}'),
                      uri: widget.artworkUri,
                      thumbnailUri: widget.thumbnailUri,
                      size: 40,
                      borderRadius: 6,
                      colorSeed: widget.track.title,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.foreground,
                            ),
                          ),
                          Text(
                            widget.track.artist,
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
                    const SizedBox(width: 8),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          widget.arrivalLabel,
                          key: Key('queue_plays_in_${widget.reorderIndex + 1}'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colors.mutedForeground,
                          ),
                        ),
                        Text(
                          widget.durationLabel,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                    ReorderableDragStartListener(
                      index: widget.reorderIndex,
                      child: SizedBox(
                        width: 36,
                        height: 48,
                        child: Icon(
                          FLucideIcons.gripVertical,
                          size: 16,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
