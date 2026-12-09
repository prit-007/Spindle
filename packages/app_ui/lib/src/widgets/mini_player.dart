import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/window_size_class.dart';

String _formatBarDuration(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Adaptive bottom transport bar:
/// - Compact/medium: swipeable mini player (swipe up to open, swipe left/right to skip)
///   with a top-edge progress line.
/// - Desktop/expanded: persistent full-width player bar with artwork, transport,
///   interactive seekbar, volume control, and queue/now-playing toggle.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    required this.controller,
    this.onOpenNowPlaying,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onOpenNowPlaying;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final track = controller.currentTrack;
          if (track == null) {
            return const SizedBox.shrink();
          }
          return _buildContent(context, track);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, Track track) {

    final width = MediaQuery.sizeOf(context).width;
    final sizeClass = windowSizeClassFor(width);
    final isDesktop =
        sizeClass == WindowSizeClass.expanded ||
        sizeClass == WindowSizeClass.large;

    if (isDesktop) {
      return _DesktopPlayerBar(
        controller: controller,
        track: track,
        onOpenNowPlaying: onOpenNowPlaying,
      );
    }

    final colors = context.theme.colors;
    final rawAccent = controller.activeAccentColor(colors.primary);
    final accent = NowPlayingPalette.resolveTint(rawAccent);
    final onAccent = NowPlayingPalette.onAccentColor(accent);
    final durationMs = track.duration.inMilliseconds;
    final progress = durationMs > 0
        ? (controller.playback.position.inMilliseconds / durationMs).clamp(
            0.0,
            1.0,
          )
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -250) {
            onOpenNowPlaying?.call();
          }
        },
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250) {
            controller.next();
          } else if (v > 250) {
            controller.previous();
          }
        },
        child: GlassSurface(
          key: const Key('mini_player'),
          borderRadius: BorderRadius.circular(22),
          blurSigma: 20,
          opacity: 0.82,
          accentBorderColor: accent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: const Key('mini_player_info'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onOpenNowPlaying,
                        child: Row(
                          children: [
                            AnimatedScale(
                              scale: controller.isPlaying ? 1.0 : 0.94,
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              child: TrackArtwork(
                                uri: controller.resolvedArtworkUri(track),
                                size: 42,
                                borderRadius: 12,
                                icon: FLucideIcons.music2,
                                colorSeed: track.album ?? track.artist,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (controller.isPlaying) ...[
                              const SizedBox(width: 8),
                              AudioEqualizerBars(
                                isPlaying: true,
                                color: accent,
                                size: 15,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton.icon(
                      key: const Key('mini_player_radio'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => controller.startRadio(),
                      child: Icon(
                        FLucideIcons.radio,
                        size: 16,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(width: 2),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: controller.previous,
                      child: const Icon(FLucideIcons.skipBack, size: 17),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: controller.togglePlay,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          controller.isPlaying
                              ? FLucideIcons.pause
                              : FLucideIcons.play,
                          size: 18,
                          color: onAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: controller.next,
                      child: const Icon(FLucideIcons.skipForward, size: 17),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 3,
                width: double.infinity,
                child: ValueListenableBuilder<PlaybackSnapshot>(
                  valueListenable: controller.playbackListenable,
                  builder: (context, snapshot, _) {
                    final p = durationMs > 0
                        ? (snapshot.position.inMilliseconds / durationMs)
                            .clamp(0.0, 1.0)
                        : progress;
                    return ColoredBox(
                      color: colors.border.withValues(alpha: 0.45),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: p,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.55),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopPlayerBar extends StatelessWidget {
  const _DesktopPlayerBar({
    required this.controller,
    required this.track,
    this.onOpenNowPlaying,
  });

  final PlayerController controller;
  final Track track;
  final VoidCallback? onOpenNowPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final rawAccent = controller.activeAccentColor(colors.primary);
    final accent = NowPlayingPalette.resolveTint(rawAccent);
    final onAccent = NowPlayingPalette.onAccentColor(accent);
    final totalMs = track.duration.inMilliseconds;

    final signalLabel = [
      if (track.format != null && track.format!.isNotEmpty)
        track.format!.toUpperCase(),
      if (track.sampleRate != null)
        '${(track.sampleRate! / 1000).toStringAsFixed(track.sampleRate! % 1000 == 0 ? 0 : 1)} kHz',
    ].join(' • ');

    return GlassSurface(
      key: const Key('desktop_player_bar'),
      borderRadius: BorderRadius.zero,
      blurSigma: 20,
      opacity: 0.84,
      accentBorderColor: accent,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          // Left (30%): 52x52 Artwork + Title/Artist + Signal pill
          Expanded(
            flex: 3,
            child: GestureDetector(
              key: const Key('mini_player_info'),
              behavior: HitTestBehavior.opaque,
              onTap: onOpenNowPlaying,
              child: Row(
                children: [
                  TrackArtwork(
                    uri: controller.resolvedArtworkUri(track),
                    size: 52,
                    borderRadius: 12,
                    icon: FLucideIcons.music2,
                    colorSeed: track.album ?? track.artist,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (signalLabel.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  signalLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
            ),
          ),
          const SizedBox(width: 16),
          // Center (40%): Circular Pill Transport + Interactive Seekbar
          Expanded(
            flex: 4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: controller.toggleShuffle,
                      child: Icon(
                        FLucideIcons.shuffle,
                        size: 16,
                        color: controller.shuffleEnabled
                            ? accent
                            : colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(width: 6),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.sm,
                      onPress: controller.previous,
                      child: const Icon(FLucideIcons.skipBack, size: 18),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: controller.togglePlay,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          controller.isPlaying
                              ? FLucideIcons.pause
                              : FLucideIcons.play,
                          size: 18,
                          color: onAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.sm,
                      onPress: controller.next,
                      child: const Icon(FLucideIcons.skipForward, size: 18),
                    ),
                    const SizedBox(width: 6),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: controller.cycleRepeatMode,
                      child: Icon(
                        controller.repeatMode == RepeatMode.one
                            ? FLucideIcons.repeat1
                            : FLucideIcons.repeat,
                        size: 16,
                        color: controller.repeatMode == RepeatMode.off
                            ? colors.mutedForeground
                            : accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<PlaybackSnapshot>(
                  valueListenable: controller.playbackListenable,
                  builder: (context, playback, _) {
                    final progress = totalMs > 0
                        ? (playback.position.inMilliseconds / totalMs).clamp(
                            0.0,
                            1.0,
                          )
                        : 0.0;
                    return Row(
                      children: [
                        Text(
                          _formatBarDuration(playback.position),
                          style: TextStyle(
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.mutedForeground,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _InteractiveBar(
                            value: progress,
                            height: 5,
                            fillColor: accent,
                            trackColor: colors.border,
                            onChanged: totalMs <= 0
                                ? null
                                : (f) => controller.seek(
                                    Duration(
                                      milliseconds: (totalMs * f).round(),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _formatBarDuration(track.duration),
                          style: TextStyle(
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          // Right (30%): Equalizer + Stadium Volume Bar + Expand
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (controller.isPlaying) ...[
                  AudioEqualizerBars(
                    isPlaying: true,
                    color: accent,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                ],
                FButton.icon(
                  key: const Key('desktop_mute_button'),
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.sm,
                  onPress: controller.toggleMute,
                  child: Icon(
                    controller.isMuted || controller.volume == 0
                        ? FLucideIcons.volumeX
                        : FLucideIcons.volume2,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: _InteractiveBar(
                      value: controller.volume,
                      height: 6,
                      fillColor: accent,
                      trackColor: colors.border,
                      onChanged: controller.setVolume,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FButton.icon(
                  key: const Key('desktop_expand_button'),
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  onPress: onOpenNowPlaying,
                  child: const Icon(FLucideIcons.listMusic, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveBar extends StatelessWidget {
  const _InteractiveBar({
    required this.value,
    required this.fillColor,
    required this.trackColor,
    this.height = 4,
    this.onChanged,
  });

  final double value;
  final Color fillColor;
  final Color trackColor;
  final double height;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onChanged == null || constraints.maxWidth <= 0
            ? null
            : (d) => onChanged!(
                (d.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
              ),
        onHorizontalDragUpdate: onChanged == null || constraints.maxWidth <= 0
            ? null
            : (d) => onChanged!(
                (d.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: height,
              width: constraints.maxWidth,
              child: ColoredBox(
                color: trackColor,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value.clamp(0.0, 1.0),
                  child: ColoredBox(color: fillColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
