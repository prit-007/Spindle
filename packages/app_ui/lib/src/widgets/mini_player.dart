import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RepeatMode, TickerProvider;
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/smoothed_progress.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/immersive_marquee.dart';
import 'package:app_ui/src/widgets/marquee_text.dart';
import 'package:app_ui/src/widgets/shared_artwork_hero.dart';
import 'package:app_ui/src/widgets/solid_play_icon.dart';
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
class MiniPlayer extends StatefulWidget {
  const MiniPlayer({
    required this.controller,
    this.onOpenNowPlaying,
    this.onOpenUpNext,
    super.key,
  });

  final PlayerController controller;
  final void Function(Rect? sourceRect)? onOpenNowPlaying;
  final VoidCallback? onOpenUpNext;

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> with TickerProviderStateMixin {
  late final SmoothedProgress _smoothedProgress;

  @override
  void initState() {
    super.initState();
    _smoothedProgress = SmoothedProgress(vsync: this);
    widget.controller.playbackListenable.addListener(_onPlaybackChanged);
  }

  void _onPlaybackChanged() {
    final snapshot = widget.controller.playbackListenable.value;
    _smoothedProgress.sync(
      position: snapshot.position,
      duration: widget.controller.currentTrack?.duration ?? snapshot.duration,
      speed: widget.controller.dspProfile.playbackSpeed,
      isPlaying: snapshot.status == PlaybackStatus.playing,
    );
  }

  @override
  void dispose() {
    widget.controller.playbackListenable.removeListener(_onPlaybackChanged);
    _smoothedProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final track = widget.controller.currentTrack;
          if (track == null) {
            return const SizedBox.shrink();
          }
          return _buildContent(context, track);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, Track track) {
    final size = MediaQuery.sizeOf(context);
    final layoutClass = consoleLayoutClassFor(size);
    final isCompactLandscape =
        layoutClass == ConsoleLayoutClass.compactLandscape;
    final isDesktop = !isCompactLandscape && size.width >= 840;

    if (isDesktop) {
      return _DesktopPlayerBar(
        controller: widget.controller,
        track: track,
        smoothedProgress: _smoothedProgress,
        onOpenNowPlaying: widget.onOpenNowPlaying,
        onOpenUpNext: widget.onOpenUpNext,
      );
    }

    final colors = context.theme.colors;
    final rawAccent = widget.controller.activeAccentColor(colors.primary);
    final accent = NowPlayingPalette.resolveTint(rawAccent);
    final onAccent = NowPlayingPalette.onAccentColor(accent);
    final playback = widget.controller.playback;
    final remaining = (track.duration - playback.position).isNegative
        ? Duration.zero
        : track.duration - playback.position;

    return Padding(
      padding: isCompactLandscape
          ? const EdgeInsets.fromLTRB(12, 4, 12, 6)
          : const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: GestureDetector(
        onLongPress: () => showFSheet<void>(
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
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                FButton(
                  variant: FButtonVariant.outline,
                  onPress: () {
                    widget.controller.startSleepTimer(
                      const Duration(minutes: 15),
                    );
                    Navigator.of(sleepCtx).pop();
                  },
                  child: const Text('15 minutes'),
                ),
                const SizedBox(height: 8),
                FButton(
                  key: const Key('mini_player_sleep_end_of_track'),
                  variant: FButtonVariant.outline,
                  onPress: () {
                    widget.controller.startEndOfTrackSleepTimer();
                    Navigator.of(sleepCtx).pop();
                  },
                  child: const Text('End of track'),
                ),
              ],
            ),
          ),
        ),
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -250) {
            final box = context.findRenderObject() as RenderBox?;
            final rect = box == null
                ? null
                : (box.localToGlobal(Offset.zero) & box.size);
            widget.onOpenNowPlaying?.call(rect);
          }
        },
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250) {
            HapticFeedback.selectionClick();
            widget.controller.next();
          } else if (v > 250) {
            HapticFeedback.selectionClick();
            widget.controller.previous();
          }
        },
        child: DecoratedBox(
          key: const Key('mini_player'),
          decoration: BoxDecoration(
            color: colors.muted,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 2,
                  width: double.infinity,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _smoothedProgress.fractionListenable,
                    builder: (context, fraction, _) {
                      if (widget.controller.playback.status ==
                          PlaybackStatus.loading) {
                        return ColoredBox(
                          key: const Key('mini_player_buffering_bar'),
                          color: colors.border.withValues(alpha: 0.45),
                          child: Align(
                            alignment: Alignment.center,
                            child: FractionallySizedBox(
                              widthFactor: 0.35,
                              child: ColoredBox(color: accent),
                            ),
                          ),
                        );
                      }
                      return ColoredBox(
                        color: colors.border.withValues(alpha: 0.45),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: fraction.clamp(0.0, 1.0),
                          child: ColoredBox(color: accent),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  height: isCompactLandscape ? 50 : 62,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            key: const Key('mini_player_info'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              widget.controller.logger.info(
                                'Mini player: opened Now Playing',
                              );
                              final box =
                                  context.findRenderObject() as RenderBox?;
                              final rect = box == null
                                  ? null
                                  : (box.localToGlobal(Offset.zero) & box.size);
                              widget.onOpenNowPlaying?.call(rect);
                            },
                            child: Row(
                              children: [
                                GestureDetector(
                                  key: const Key('mini_player_disc_tap'),
                                  onDoubleTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.controller.toggleFavorite(track);
                                  },
                                  child: SizedBox(
                                    width: isCompactLandscape ? 40 : 42,
                                    height: isCompactLandscape ? 40 : 42,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        ClipOval(
                                          child: SharedArtworkHero(
                                            origin: HeroOrigin.miniPlayer,
                                            sourceId: track.sourceId,
                                            entityId: track.id,
                                            artworkUri: widget.controller
                                                .resolvedArtworkUri(track),
                                            thumbnailUri: widget.controller
                                                .resolvedThumbnailUri(track),
                                            size: isCompactLandscape ? 40 : 42,
                                            borderRadius: isCompactLandscape
                                                ? 20
                                                : 21,
                                            active: false,
                                          ),
                                        ),
                                        IgnorePointer(
                                          child: Container(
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
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ImmersiveMarquee(
                                        text: MetadataCleaner.clean(
                                          track.title,
                                        ),
                                        fadeColor: colors.muted,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      ImmersiveMarquee(
                                        text: MetadataCleaner.clean(
                                          track.artist,
                                        ),
                                        fadeColor: colors.muted,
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
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 30,
                          height: 34,
                          child: FButton.icon(
                            key: const Key('mini_player_favorite'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () {
                              HapticFeedback.selectionClick();
                              widget.controller.toggleFavorite(track);
                            },
                            child: Icon(
                              FLucideIcons.heart,
                              size: 15,
                              color: widget.controller.isFavorite(track.id)
                                  ? accent
                                  : colors.mutedForeground,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 30,
                          height: 34,
                          child: FButton.icon(
                            key: const Key('mini_player_prev'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () {
                              widget.controller.logger.info(
                                'Mini player: previous',
                              );
                              widget.controller.previous();
                            },
                            child: const Icon(FLucideIcons.skipBack, size: 16),
                          ),
                        ),
                        const SizedBox(width: 2),
                        GestureDetector(
                          key: const Key('mini_player_play_pause'),
                          onTap: () {
                            widget.controller.logger.info(
                              'Mini player: '
                              '${widget.controller.isPlaying ? 'pause' : 'play'}',
                            );
                            widget.controller.togglePlay();
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: widget.controller.isPlaying
                                ? Icon(
                                    FLucideIcons.pause,
                                    size: 17,
                                    color: onAccent,
                                  )
                                : SolidPlayIcon(size: 17, color: onAccent),
                          ),
                        ),
                        const SizedBox(width: 2),
                        SizedBox(
                          width: 30,
                          height: 34,
                          child: FButton.icon(
                            key: const Key('mini_player_next'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () {
                              widget.controller.logger.info(
                                'Mini player: next',
                              );
                              widget.controller.next();
                            },
                            child: const Icon(
                              FLucideIcons.skipForward,
                              size: 16,
                            ),
                          ),
                        ),
                        if (widget.onOpenUpNext != null)
                          SizedBox(
                            width: 30,
                            height: 34,
                            child: FButton.icon(
                              key: const Key('mini_player_up_next_btn'),
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: widget.onOpenUpNext,
                              child: const Icon(
                                FLucideIcons.listMusic,
                                size: 15,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (widget.controller.dspProfile.crossfade > Duration.zero &&
                    playback.isPlaying &&
                    remaining > Duration.zero &&
                    remaining <= widget.controller.dspProfile.crossfade &&
                    widget.controller.queue.currentIndex >= 0 &&
                    widget.controller.queue.currentIndex + 1 <
                        widget.controller.queue.tracks.length) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: FBadge(
                      key: const Key('crossfade_peek_pill'),
                      variant: FBadgeVariant.secondary,
                      child: Text(
                        'Fading into: '
                        '${widget.controller.queue.tracks[widget.controller.queue.currentIndex + 1].title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
    required this.smoothedProgress,
    this.onOpenNowPlaying,
    this.onOpenUpNext,
  });

  final PlayerController controller;
  final Track track;
  final SmoothedProgress smoothedProgress;
  final void Function(Rect? sourceRect)? onOpenNowPlaying;
  final VoidCallback? onOpenUpNext;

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

    final playback = controller.playback;
    final remaining = (track.duration - playback.position).isNegative
        ? Duration.zero
        : track.duration - playback.position;

    return GlassSurface(
      key: const Key('desktop_player_bar'),
      borderRadius: BorderRadius.zero,
      blurSigma: 20,
      opacity: 0.84,
      accentBorderColor: accent.withValues(
        alpha: controller.isPlaying ? 0.36 : 0.18,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          // Left (30%): 52x52 Artwork + Title/Artist + Signal pill
          Expanded(
            flex: 3,
            child: GestureDetector(
              key: const Key('mini_player_info'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                controller.logger.info('Mini player: opened Now Playing');
                onOpenNowPlaying?.call(null);
              },
              child: Row(
                children: [
                  SharedArtworkHero(
                    origin: HeroOrigin.miniPlayer,
                    sourceId: track.sourceId,
                    entityId: track.id,
                    artworkUri: controller.resolvedArtworkUri(track),
                    thumbnailUri: controller.resolvedThumbnailUri(track),
                    size: 52,
                    borderRadius: 12,
                    active: controller.isPlaying,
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
                              child: MarqueeText(
                                MetadataCleaner.clean(track.title),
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
                        MarqueeText(
                          MetadataCleaner.clean(track.artist),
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
                if (controller.dspProfile.crossfade > Duration.zero &&
                    playback.isPlaying &&
                    remaining > Duration.zero &&
                    remaining <= controller.dspProfile.crossfade &&
                    controller.queue.currentIndex >= 0 &&
                    controller.queue.currentIndex + 1 <
                        controller.queue.tracks.length) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FBadge(
                      key: const Key('crossfade_peek_pill'),
                      variant: FBadgeVariant.secondary,
                      child: Text(
                        'Fading into: '
                        '${controller.queue.tracks[controller.queue.currentIndex + 1].title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () {
                        controller.logger.info(
                          'Mini player: shuffle '
                          '${controller.shuffleEnabled ? 'off' : 'on'}',
                        );
                        controller.toggleShuffle();
                      },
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
                      onPress: () {
                        controller.logger.info('Mini player: previous');
                        controller.previous();
                      },
                      child: const Icon(FLucideIcons.skipBack, size: 18),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        controller.logger.info(
                          'Mini player: '
                          '${controller.isPlaying ? 'pause' : 'play'}',
                        );
                        controller.togglePlay();
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: controller.isPlaying
                            ? Icon(
                                FLucideIcons.pause,
                                size: 18,
                                color: onAccent,
                              )
                            : SolidPlayIcon(size: 18, color: onAccent),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.sm,
                      onPress: () {
                        controller.logger.info('Mini player: next');
                        controller.next();
                      },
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
                Row(
                  children: [
                    ValueListenableBuilder<Duration>(
                      valueListenable: smoothedProgress.clockListenable,
                      builder: (context, position, _) {
                        return Text(
                          _formatBarDuration(position),
                          style: TextStyle(
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.mutedForeground,
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ValueListenableBuilder<double>(
                        valueListenable: smoothedProgress.fractionListenable,
                        builder: (context, fraction, _) {
                          return _InteractiveBar(
                            value: fraction.clamp(0.0, 1.0),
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
                          );
                        },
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
                  AudioEqualizerBars(isPlaying: true, color: accent, size: 16),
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
                if (onOpenUpNext != null) ...[
                  FButton.icon(
                    key: const Key('mini_player_up_next_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: onOpenUpNext,
                    child: const Icon(FLucideIcons.listMusic, size: 18),
                  ),
                  const SizedBox(width: 4),
                ],
                FButton.icon(
                  key: const Key('desktop_expand_button'),
                  variant: FButtonVariant.outline,
                  size: FButtonSizeVariant.sm,
                  onPress: () => onOpenNowPlaying?.call(null),
                  child: const Icon(FLucideIcons.maximize2, size: 16),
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
