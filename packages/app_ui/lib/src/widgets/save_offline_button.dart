import 'dart:async';
import 'dart:math' as math;

import 'package:app_ui/src/player_controller.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Smoothly animated circular download progress ring with optional `%` label.
class DownloadProgressRing extends StatelessWidget {
  const DownloadProgressRing({
    required this.progress,
    this.color,
    this.size = 18,
    this.showLabel = true,
    super.key,
  });

  final double progress;
  final Color? color;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final activeColor = color ?? colors.primary;
    final clamped = progress.clamp(0.0, 1.0);
    final pct = (clamped * 100).round();

    return Semantics(
      label: 'Downloading $pct percent',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: clamped),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => CustomPaint(
                size: Size.square(size),
                painter: _DownloadRingPainter(
                  progress: value,
                  color: activeColor,
                  trackColor: activeColor.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
          if (showLabel) ...[
            const SizedBox(width: 5),
            Text(
              '$pct%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.foreground,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

final class _DownloadRingPainter extends CustomPainter {
  const _DownloadRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (size.shortestSide * 0.13).clamp(1.8, 3.0);
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep <= 0.001) return;
    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_DownloadRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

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
    var savedCount = 0;
    var activeProgressSum = 0.0;
    var activeCount = 0;
    for (final t in downloadable) {
      if (controller.isTrackDownloaded(t.id)) {
        savedCount++;
      } else {
        final p = controller.downloadProgressFor(t.id);
        if (p != null) {
          activeCount++;
          activeProgressSum += p;
        }
      }
    }
    final allSaved = savedCount == downloadable.length;
    final isDownloading = activeCount > 0;
    final batchProgress = downloadable.isEmpty
        ? 0.0
        : (savedCount + activeProgressSum) / downloadable.length;

    return FButton(
      key: buttonKey,
      variant: FButtonVariant.outline,
      size: FButtonSizeVariant.sm,
      mainAxisSize: MainAxisSize.min,
      prefix: isDownloading
          ? DownloadProgressRing(
              progress: batchProgress,
              size: 15,
              showLabel: false,
            )
          : Icon(
              allSaved ? FLucideIcons.circleCheck : FLucideIcons.download,
              size: 15,
            ),
      onPress: (allSaved || isDownloading)
          ? null
          : () {
              for (final t in downloadable) {
                if (!controller.isTrackDownloaded(t.id)) {
                  unawaited(controller.downloadTrack(t));
                }
              }
            },
      child: Text(
        isDownloading
            ? 'Saving $savedCount/${downloadable.length}'
            : (allSaved ? 'Offline Ready' : 'Save Offline'),
      ),
    );
  }
}

/// Compact per-track download icon button with live `%` ring and saved state.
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
        child: DownloadProgressRing(progress: dlProg, size: 16),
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
