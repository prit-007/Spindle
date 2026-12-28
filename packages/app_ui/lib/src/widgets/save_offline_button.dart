import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Batch "Save Offline" button for any track collection (album, artist, playlist)
/// that contains at least one remote non-live track.
class SaveOfflineBatchButton extends StatelessWidget {
  const SaveOfflineBatchButton({
    required this.controller,
    required this.tracks,
    this.buttonKey,
    super.key,
  });

  final PlayerController controller;
  final List<Track> tracks;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final downloadable = tracks
        .where((t) => t.sourceId != 'local' && !t.isLiveStream)
        .toList(growable: false);
    if (downloadable.isEmpty) {
      return const SizedBox.shrink();
    }
    final allSaved = downloadable.every(
      (t) => controller.isTrackDownloaded(t.id),
    );
    return FButton(
      key: buttonKey,
      variant: FButtonVariant.outline,
      size: FButtonSizeVariant.sm,
      mainAxisSize: MainAxisSize.min,
      prefix: Icon(
        allSaved ? FLucideIcons.circleCheck : FLucideIcons.download,
        size: 15,
      ),
      onPress: allSaved
          ? null
          : () {
              for (final t in downloadable) {
                if (!controller.isTrackDownloaded(t.id)) {
                  unawaited(controller.downloadTrack(t));
                }
              }
            },
      child: Text(allSaved ? 'Offline Ready' : 'Save Offline'),
    );
  }
}

/// Compact per-track download icon button with live `%` progress and saved state.
class TrackDownloadIconButton extends StatelessWidget {
  const TrackDownloadIconButton({
    required this.controller,
    required this.track,
    this.buttonKey,
    super.key,
  });

  final PlayerController controller;
  final Track track;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    if (track.sourceId == 'local' || track.isLiveStream) {
      return const SizedBox.shrink();
    }
    final dlProg = controller.downloadProgressFor(track.id);
    final isDl = controller.isTrackDownloaded(track.id);
    if (dlProg != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          '${(dlProg * 100).round()}%',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      );
    }
    return FButton.icon(
      key: buttonKey,
      variant: FButtonVariant.ghost,
      size: FButtonSizeVariant.xs,
      onPress: isDl ? null : () => unawaited(controller.downloadTrack(track)),
      child: Icon(
        isDl ? FLucideIcons.circleCheck : FLucideIcons.download,
        size: 15,
      ),
    );
  }
}
