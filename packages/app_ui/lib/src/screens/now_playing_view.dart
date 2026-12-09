import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/spectrum_analyzer.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';
import 'package:app_ui/src/window_size_class.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:forui/forui.dart';
import 'package:local_ai/local_ai.dart';

String? _dapBadgeText(Track track) {
  final format = track.format?.toUpperCase();
  final isLossy =
      format == 'MP3' || format == 'AAC' || format == 'OGG' || format == 'OPUS';
  if (isLossy && track.bitrate == null) {
    return null;
  }
  final parts = <String>[
    if (format != null && format.isNotEmpty) format,
    if (track.sampleRate != null)
      '${(track.sampleRate! / 1000).toStringAsFixed(track.sampleRate! % 1000 == 0 ? 0 : 1)} kHz',
    if (track.bitrate != null) '${track.bitrate} kbps',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Deterministic fallback waveform peaks when a track has not been indexed yet.
List<double> _fallbackPeaks(String trackId) {
  final rng = math.Random(trackId.hashCode);
  return List<double>.generate(64, (i) {
    final wave = 0.35 + 0.45 * math.sin(i * 0.28).abs();
    return (wave * (0.55 + rng.nextDouble() * 0.45)).clamp(0.15, 1.0);
  });
}

/// Now Playing sheet: Metrolist/Walkman-inspired player with poster artwork,
/// Hi-Res badge, waveform seekbar, transport, and Lyrics/Queue/Info tabs.
class NowPlayingView extends StatefulWidget {
  const NowPlayingView({
    required this.controller,
    this.onClose,
    this.liteMode = false,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onClose;
  final bool liteMode;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView>
    with SingleTickerProviderStateMixin {
  bool _fullHeightLyrics = false;
  bool _showRemaining = false;
  bool _playPressed = false;
  bool _artPressed = false;
  int _stageMode = 0;
  double _dragOffsetY = 0;
  late final AnimationController _breatheController;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  ({Track track, int index})? _pendingRemoved;
  Timer? _undoTimer;
  PlaylistCopilotResult? _copilotResult;
  bool _loadingCopilot = false;

  PlayerController get controller => widget.controller;
  VoidCallback? get onClose => widget.onClose;
  bool get liteMode => widget.liteMode;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    controller.addListener(_syncBreathing);
    _syncBreathing();
  }

  void _syncBreathing() {
    final shouldBreathe = controller.isPlaying && !liteMode;
    if (shouldBreathe && !_breatheController.isAnimating) {
      _breatheController.repeat(reverse: true);
    } else if (!shouldBreathe && _breatheController.isAnimating) {
      _breatheController.stop();
    }
  }

  @override
  void didUpdateWidget(NowPlayingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_syncBreathing);
      controller.addListener(_syncBreathing);
    }
    _syncBreathing();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _sheetController.dispose();
    controller.removeListener(_syncBreathing);
    _breatheController.dispose();
    super.dispose();
  }

  void _toggleDrawer() {
    if (!_sheetController.isAttached) return;
    final target = _sheetController.size > 0.4 ? 0.14 : 0.88;
    unawaited(
      _sheetController.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _removeQueueWithUndo(int index, Track item) {
    _undoTimer?.cancel();
    controller.removeFromQueue(index);
    setState(() => _pendingRemoved = (track: item, index: index));
    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _pendingRemoved = null);
      }
    });
  }

  void _undoQueueRemoval() {
    final removed = _pendingRemoved;
    if (removed == null) return;
    _undoTimer?.cancel();
    controller.addToQueue(removed.track);
    final lastIndex = controller.queue.length - 1;
    final targetIndex = removed.index.clamp(0, lastIndex);
    if (lastIndex != targetIndex) {
      controller.moveQueueItem(lastIndex, targetIndex);
    }
    setState(() => _pendingRemoved = null);
  }

  @override
  Widget build(BuildContext context) {
    final track = controller.currentTrack;
    if (track == null) {
      return const Center(child: Text('No track loaded'));
    }

    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final sizeClass = windowSizeClassFor(width);
    final wide =
        sizeClass == WindowSizeClass.expanded ||
        sizeClass == WindowSizeClass.large;
    final artSize = wide
        ? math.min(width * 0.34, 420.0)
        : math.min(width * 0.68, 300.0);
    final dragFraction =
        size.height > 0 ? (_dragOffsetY / size.height).clamp(0.0, 1.0) : 0.0;
    final dragScale = 1.0 - (dragFraction * 0.04);
    final dragRadius = dragFraction * 24.0;

    final Widget body = wide
        ? Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          child: ListenableBuilder(
                            listenable: controller,
                            builder: (context, _) {
                              final current = controller.currentTrack ?? track;
                              return _trackHero(context, current, artSize: artSize);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          controller,
                          controller.playbackListenable,
                        ]),
                        builder: (context, _) {
                          final current = controller.currentTrack ?? track;
                          return _transport(
                            context,
                            controller.playback,
                            current,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 6,
                  child: FCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _lyricsAndQueueTabs(context),
                    ),
                  ),
                ),
              ],
            ),
          )
        : _fullHeightLyrics
            ? Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _lyricsAndQueueTabs(context),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        controller,
                        controller.playbackListenable,
                      ]),
                      builder: (context, _) {
                        final current = controller.currentTrack ?? track;
                        return _transport(
                          context,
                          controller.playback,
                          current,
                        );
                      },
                    ),
                  ),
                ],
              )
            : Stack(
                children: [
                  Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              ListenableBuilder(
                                listenable: controller,
                                builder: (context, _) {
                                  final current =
                                      controller.currentTrack ?? track;
                                  return _trackHero(
                                    context,
                                    current,
                                    artSize: artSize,
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 78),
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            controller,
                            controller.playbackListenable,
                          ]),
                          builder: (context, _) {
                            final current = controller.currentTrack ?? track;
                            return _transport(
                              context,
                              controller.playback,
                              current,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  DraggableScrollableSheet(
                    controller: _sheetController,
                    initialChildSize: 0.13,
                    minChildSize: 0.13,
                    maxChildSize: 0.88,
                    snap: true,
                    snapSizes: const [0.13, 0.88],
                    builder: (context, scrollController) {
                      final colors = context.theme.colors;
                      final accent = controller.activeAccentColor(
                        colors.primary,
                      );
                      return GlassSurface(
                        key: const Key('now_playing_drawer'),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                        liteMode: liteMode,
                        opacity: 0.88,
                        accentBorderColor: accent,
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _toggleDrawer,
                              child: Column(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: colors.mutedForeground.withValues(
                                        alpha: 0.45,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'UP NEXT • LYRICS • SPECS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 440,
                              child: _lyricsAndQueueTabs(context),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );

    final Widget surface = Stack(
      fit: StackFit.expand,
      children: [
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final colors = context.theme.colors;
            final current = controller.currentTrack ?? track;
            return AmbientBackdrop(
              artworkUri: controller.resolvedArtworkUri(current),
              tint: controller.activeAccentColor(colors.primary),
              baseColor: colors.background,
              enableBlur: controller.blurAmbientBackdrop,
              liteMode: liteMode,
              isPlaying: controller.isPlaying,
            );
          },
        ),
        SafeArea(
          child: Column(
            children: [
              _topBar(context, track),
              Expanded(child: body),
            ],
          ),
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): ?onClose,
      },
      child: Focus(
        autofocus: true,
        child: (!wide && onClose != null)
            ? GestureDetector(
                onVerticalDragUpdate: (details) {
                  setState(() {
                    _dragOffsetY =
                        (_dragOffsetY + details.delta.dy).clamp(0.0, size.height);
                  });
                },
                onVerticalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (_dragOffsetY > size.height * 0.35 || velocity > 700) {
                    setState(() => _dragOffsetY = 0);
                    onClose?.call();
                  } else {
                    setState(() => _dragOffsetY = 0);
                  }
                },
                onVerticalDragCancel: () => setState(() => _dragOffsetY = 0),
                child: Transform.translate(
                  offset: Offset(0, _dragOffsetY * 0.45),
                  child: Transform.scale(
                    scale: dragScale,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(dragRadius),
                      child: surface,
                    ),
                  ),
                ),
              )
            : surface,
      ),
    );
  }

  Widget _topBar(BuildContext context, Track track) {
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          if (onClose != null)
            SizedBox(
              width: 44,
              height: 44,
              child: FButton.icon(
                key: const Key('close_now_playing'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.sm,
                onPress: onClose,
                child: const Icon(FLucideIcons.chevronDown),
              ),
            )
          else
            const SizedBox(width: 44),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'PLAYING FROM',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  track.album ?? 'Library',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: FButton.icon(
              key: const Key('start_radio_button'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              onPress: () => controller.startRadio(),
              child: const Icon(FLucideIcons.radio, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackHero(
    BuildContext context,
    Track track, {
    required double artSize,
  }) {
    final colors = context.theme.colors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isPlaying = controller.isPlaying;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final switchDuration = disableAnimations
        ? Duration.zero
        : (liteMode
            ? const Duration(milliseconds: 180)
            : const Duration(milliseconds: 360));
    return Column(
      children: [
        GestureDetector(
          onTapDown: (_) => setState(() => _artPressed = true),
          onTapUp: (_) => setState(() => _artPressed = false),
          onTapCancel: () => setState(() => _artPressed = false),
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _stageMode = (_stageMode + 1) % 3);
          },
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -300) {
              controller.next();
            } else if (v > 300) {
              controller.previous();
            }
          },
          child: AnimatedBuilder(
            animation: _breatheController,
            builder: (context, child) {
              final breathe = (!liteMode && !disableAnimations && isPlaying)
                  ? 1.0 + 0.012 * Curves.easeInOutSine.transform(_breatheController.value)
                  : 1.0;
              return Transform.scale(scale: breathe, child: child);
            },
            child: AnimatedScale(
              scale: _artPressed ? 0.97 : (isPlaying ? 1.0 : 0.94),
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeInOutCubic,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: tint.withValues(alpha: isPlaying ? 0.45 : 0.22),
                      blurRadius: 48,
                      offset: const Offset(0, 24),
                    ),
                  ],
                ),
                child: RepaintBoundary(
                  child: AnimatedSwitcher(
                    duration: switchDuration,
                    reverseDuration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final offset = Tween<Offset>(
                        begin: const Offset(0.08, 0),
                        end: Offset.zero,
                      ).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: offset, child: child),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey('${track.sourceId}:${track.id}:$_stageMode'),
                      child: switch (_stageMode) {
                        1 => GlassSurface(
                            borderRadius: BorderRadius.circular(24),
                            liteMode: liteMode,
                            accentBorderColor: tint,
                            padding: const EdgeInsets.all(20),
                            child: SizedBox(
                              width: artSize,
                              height: artSize,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '24-BAND SPECTRUM',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: SpectrumVisualizer(
                                      color: tint,
                                      seed: track.id.hashCode,
                                      isPlaying: isPlaying,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        2 => SizedBox(
                            width: artSize,
                            height: artSize,
                            child: SingleChildScrollView(
                              child: _metadata(context, track),
                            ),
                          ),
                        _ => _artwork(context, track, size: artSize),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          track.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          track.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            color: colors.foreground.withValues(alpha: 0.75),
          ),
          textAlign: TextAlign.center,
        ),
        if (_dapBadgeText(track) case final badgeText?) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: colors.border),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontFeatures: const [FontFeature.tabularFigures()],
                color: colors.foreground.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _lyricsAndQueueTabs(BuildContext context) {
    return FTabs(
      key: const ValueKey('now_playing_tabs'),
      expands: true,
      children: [
        FTabEntry(
          label: const Text('Lyrics'),
          child: Column(
            children: [
              Expanded(
                child: StreamBuilder<bool>(
                  stream: controller.lyricsIsLoading,
                  initialData: false,
                  builder: (context, isLoadingSnapshot) {
                    final isLoading = isLoadingSnapshot.data ?? false;
                    return ListenableBuilder(
                      listenable: Listenable.merge([
                        controller,
                        controller.playbackListenable,
                      ]),
                      builder: (context, _) => LyricsView(
                        lyrics: controller.currentLyrics,
                        position: controller.playback.position,
                        isLoading: isLoading,
                        offset: controller.lyricOffset,
                        onNudgeOffset: controller.nudgeLyricOffset,
                        onResetOffset: controller.resetLyricOffset,
                        onSeekToLine: controller.seek,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  FButton.icon(
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: controller.refreshLyrics,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(FLucideIcons.refreshCcw, size: 16),
                        SizedBox(width: 6),
                        Text('Refresh lyrics'),
                      ],
                    ),
                  ),
                  FButton.icon(
                    key: const Key('expand_lyrics_button'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () =>
                        setState(() => _fullHeightLyrics = !_fullHeightLyrics),
                    child: Icon(
                      _fullHeightLyrics
                          ? FLucideIcons.minimize2
                          : FLucideIcons.maximize2,
                      size: 16,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        FTabEntry(
          label: const Text('Queue'),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => _queueList(context),
          ),
        ),
        FTabEntry(
          label: const Text('Info'),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final track = controller.currentTrack;
              if (track == null) {
                return const SizedBox.shrink();
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GlassSurface(
                      borderRadius: BorderRadius.circular(16),
                      accentBorderColor: context.theme.colors.primary,
                      opacity: 0.72,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                FLucideIcons.sparkles,
                                size: 15,
                                color: context.theme.colors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'AI SONIC INTELLIGENCE',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              ),
                              FBadge(
                                variant: FBadgeVariant.secondary,
                                child: Text('${controller.trainedAiEvents} events'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            controller.aiEmbeddingModelLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.theme.colors.foreground,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FButton(
                              key: const Key('now_playing_similar_radio_button'),
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: FButtonVariant.outline,
                              prefix: const Icon(FLucideIcons.radio, size: 14),
                              onPress: () => controller.startSimilarRadio(track),
                              child: const Text(
                                'More Like This',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _metadata(context, track),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _queueList(BuildContext context) {
    final queue = controller.queue;
    final colors = context.theme.colors;
    if (queue.tracks.isEmpty && _pendingRemoved == null) {
      return Center(
        child: Text(
          'Nothing up next',
          style: TextStyle(color: colors.mutedForeground),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              FButton(
                key: const Key('suggest_better_songs_btn'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                onPress: _loadingCopilot
                    ? null
                    : () async {
                        setState(() => _loadingCopilot = true);
                        final result = await controller
                            .suggestBetterPlaylistTracks(queue.tracks);
                        if (!mounted) return;
                        setState(() {
                          _copilotResult = result;
                          _loadingCopilot = false;
                        });
                      },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FLucideIcons.sparkles, size: 13, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      _loadingCopilot
                          ? 'Analyzing Taste...'
                          : 'Suggest Better Songs',
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_copilotResult != null)
                FButton.icon(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.xs,
                  onPress: () => setState(() => _copilotResult = null),
                  child: const Icon(FLucideIcons.x, size: 14),
                ),
            ],
          ),
        ),
        if (_copilotResult != null && _copilotResult!.suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassSurface(
              borderRadius: BorderRadius.circular(14),
              accentBorderColor: colors.primary,
              opacity: 0.72,
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'AI CO-PILOT PICKS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final s in _copilotResult!.suggestions.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.track.title} • ${s.track.artist}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.foreground,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${(s.matchScore * 100).round()}% Match',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          FButton(
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.primary,
                            onPress: () => controller.addToQueue(s.track),
                            child: const Text('+ Add'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => ReorderableList(
                  itemCount: queue.tracks.length,
                  onReorderItem: controller.moveQueueItem,
                  itemBuilder: (context, index) {
                    final item = queue.tracks[index];
                    final active = index == queue.currentIndex;
                    return Padding(
                      key: ValueKey('${item.sourceId}:${item.id}:$index'),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: FTile(
                        title: Text(
                          item.title,
                          style: active
                              ? TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                )
                              : null,
                        ),
                        subtitle: Text(item.artist),
                        prefix: Icon(
                          active ? FLucideIcons.volume2 : FLucideIcons.music,
                          color: active ? colors.primary : null,
                        ),
                        suffix: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Icon(
                                  FLucideIcons.gripVertical,
                                  size: 16,
                                  color: colors.mutedForeground,
                                ),
                              ),
                            ),
                            FButton.icon(
                              key: Key('remove_queue_$index'),
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: () => _removeQueueWithUndo(index, item),
                              child: const Icon(FLucideIcons.x, size: 14),
                            ),
                          ],
                        ),
                        onPress: () => controller.playAt(index),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        if (_pendingRemoved case final removed?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FCard(
              key: const Key('queue_undo_bar'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Removed ${removed.track.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton(
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      onPress: _undoQueueRemoval,
                      child: const Text('Undo'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _artwork(BuildContext context, Track track, {required double size}) {
    final uri = controller.resolvedArtworkUri(track);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodePx = (size * dpr).round().clamp(128, 1024);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.network(
          uri.toString(),
          width: size,
          height: size,
          cacheWidth: decodePx,
          gaplessPlayback: true,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              _placeholderArtwork(context, size: size),
        ),
      );
    }
    if (uri != null && uri.scheme == 'file') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.file(
          File.fromUri(uri),
          width: size,
          height: size,
          cacheWidth: decodePx,
          gaplessPlayback: true,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              _placeholderArtwork(context, size: size),
        ),
      );
    }
    return _placeholderArtwork(context, size: size);
  }

  Widget _placeholderArtwork(BuildContext context, {required double size}) {
    final colors = context.theme.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Icon(
        FLucideIcons.music2,
        size: 64,
        color: colors.mutedForeground,
      ),
    );
  }

  Widget _metadata(BuildContext context, Track track) {
    final colors = context.theme.colors;
    final dapBadge = _dapBadgeText(track);
    final dsp = controller.dspProfile;
    final hasEq = dsp.eqBands.any((b) => b.gainDb.abs() > 0.05);
    final dspStages = <String>[
      if (hasEq) 'EQ (${dsp.eqBands.length}-band)',
      if (dsp.loudnessNormalization) 'Loudness normalize',
      if (dsp.limiter) 'Limiter',
      if (dsp.crossfade > Duration.zero) 'Crossfade ${dsp.crossfade.inSeconds}s',
    ];
    final signalStages = <({String stage, String detail})>[
      (stage: 'SOURCE', detail: dapBadge ?? track.sourceId.toUpperCase()),
      const (stage: 'DECODE', detail: 'mpv • native pipeline'),
      if (dspStages.isNotEmpty)
        (stage: 'DSP', detail: dspStages.join(' → ')),
      (
        stage: 'OUTPUT',
        detail: controller.audioOutputDevice ?? 'System default',
      ),
    ];
    final rows = <Widget>[
      if (track.album != null) _row(context, 'Album', track.album!),
      if (track.composer != null) _row(context, 'Composer', track.composer!),
      if (track.genre != null) _row(context, 'Genre', track.genre!),
      if (track.year != null) _row(context, 'Year', track.year.toString()),
      if (track.trackNumber != null || track.discNumber != null)
        _row(
          context,
          'Disc / Track',
          '${track.discNumber ?? ''}/${track.trackNumber ?? ''}'.trim(),
        ),
      if (track.bitrate != null) _row(context, 'Bitrate', '${track.bitrate} kbps'),
      if (track.sampleRate != null)
        _row(context, 'Sample rate', '${track.sampleRate} Hz'),
      if (track.format != null) _row(context, 'Format', track.format!),
      _row(context, 'Source', track.sourceId.toUpperCase()),
      _row(context, 'Duration', _formatDuration(track.duration)),
    ];
    return FCard(
      key: const Key('walkman_specs_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FLucideIcons.disc3, size: 15, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      'SIGNAL PATH & METADATA',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
                if (dapBadge != null)
                  FBadge(
                    variant: FBadgeVariant.secondary,
                    child: Text(
                      dapBadge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < signalStages.length; i++) ...[
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      signalStages[i].stage,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      signalStages[i].detail,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
              if (i < signalStages.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 2, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 1,
                      height: 10,
                      color: colors.border,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: colors.mutedForeground, fontSize: 13),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _transport(
    BuildContext context,
    PlaybackSnapshot playback,
    Track track,
  ) {
    final colors = context.theme.colors;
    final rawAccent = controller.activeAccentColor(colors.primary);
    final accent = NowPlayingPalette.resolveTint(rawAccent);
    final onAccent = NowPlayingPalette.onAccentColor(accent);
    final totalMs = track.duration.inMilliseconds;
    final progress = totalMs > 0
        ? (playback.position.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final remaining = (track.duration - playback.position).isNegative
        ? Duration.zero
        : track.duration - playback.position;
    final peaks =
        (track.waveformPeaks != null && track.waveformPeaks!.isNotEmpty)
        ? track.waveformPeaks!
        : _fallbackPeaks(track.id);
    final shuffleActive = controller.shuffleEnabled;
    final repeatMode = controller.repeatMode;

    return GlassSurface(
      borderRadius: BorderRadius.circular(24),
      liteMode: liteMode,
      accentBorderColor: accent,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
          children: [
            WaveformSeekbar(
              peaks: peaks,
              progress: progress,
              duration: track.duration,
              isPlaying: playback.isPlaying,
              height: 36,
              color: colors.foreground.withValues(alpha: 0.25),
              playedColor: accent,
              onSeek: totalMs <= 0
                  ? null
                  : (fraction) => controller.seek(
                      Duration(milliseconds: (totalMs * fraction).round()),
                    ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(playback.position),
                  style: TextStyle(
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colors.mutedForeground,
                  ),
                ),
                GestureDetector(
                  key: const Key('duration_toggle'),
                  onTap: () => setState(() => _showRemaining = !_showRemaining),
                  child: Text(
                    _showRemaining
                        ? '−${_formatDuration(remaining)}'
                        : _formatDuration(track.duration),
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colors.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    _TransportIconButton(
                      key: const Key('shuffle_button'),
                      size: 44,
                      semanticLabel: shuffleActive ? 'Shuffle on' : 'Shuffle off',
                      tint: accent,
                      onTap: controller.toggleShuffle,
                      icon: Icon(
                        FLucideIcons.shuffle,
                        size: 20,
                        color: shuffleActive ? accent : colors.mutedForeground,
                      ),
                    ),
                    if (shuffleActive)
                      Positioned(
                        bottom: 4,
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                _TransportIconButton(
                  size: 48,
                  semanticLabel: 'Previous track',
                  tint: accent,
                  onTap: () {
                    if (playback.position > const Duration(seconds: 3)) {
                      controller.seek(Duration.zero);
                    } else {
                      controller.previous();
                    }
                  },
                  onLongPress: () {
                    final target =
                        playback.position - const Duration(seconds: 10);
                    controller.seek(
                      target.isNegative ? Duration.zero : target,
                    );
                  },
                  icon: Icon(
                    FLucideIcons.skipBack,
                    size: 24,
                    color: colors.foreground,
                  ),
                ),
                GestureDetector(
                  onTapDown: (_) => setState(() => _playPressed = true),
                  onTapUp: (_) => setState(() => _playPressed = false),
                  onTapCancel: () => setState(() => _playPressed = false),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.togglePlay();
                  },
                  child: Semantics(
                    button: true,
                    label: playback.isPlaying ? 'Pause' : 'Play',
                    child: AnimatedScale(
                      scale: _playPressed ? 0.94 : 1.0,
                      duration: const Duration(milliseconds: 90),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeInOutCubic,
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            playback.isPlaying
                                ? FLucideIcons.pause
                                : FLucideIcons.play,
                            key: ValueKey(playback.isPlaying),
                            size: 28,
                            color: onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _TransportIconButton(
                  size: 48,
                  semanticLabel: 'Next track',
                  tint: accent,
                  onTap: controller.next,
                  onLongPress: () {
                    final target =
                        playback.position + const Duration(seconds: 10);
                    controller.seek(
                      target > track.duration ? track.duration : target,
                    );
                  },
                  icon: Icon(
                    FLucideIcons.skipForward,
                    size: 24,
                    color: colors.foreground,
                  ),
                ),
                _TransportIconButton(
                  key: const Key('repeat_button'),
                  size: 44,
                  semanticLabel: 'Repeat ${repeatMode.name}',
                  tint: accent,
                  onTap: controller.cycleRepeatMode,
                  icon: Icon(
                    repeatMode == RepeatMode.one
                        ? FLucideIcons.repeat1
                        : FLucideIcons.repeat,
                    size: 20,
                    color: repeatMode == RepeatMode.off
                        ? colors.mutedForeground
                        : accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                FButton(
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: _stageMode == 1
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: () =>
                      setState(() => _stageMode = _stageMode == 1 ? 0 : 1),
                  child: const Text('Spectrum'),
                ),
                FButton(
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.outline,
                  onPress: () {
                    const speeds = [1.0, 1.25, 1.5, 0.75];
                    final next = speeds[(speeds.indexOf(
                              controller.dspProfile.playbackSpeed,
                            ) +
                            1) %
                        speeds.length];
                    controller.setPlaybackSpeed(next);
                  },
                  child: Text(
                    '${controller.dspProfile.playbackSpeed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x Speed',
                  ),
                ),
                FButton(
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.outline,
                  onPress: () => controller.startRadio(),
                  child: const Text('Radio'),
                ),
                FButton(
                  key: const Key('sleep_timer_pill'),
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: controller.sleepTimerRemaining != null
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: () {
                    final rem = controller.sleepTimerRemaining;
                    if (rem == null) {
                      controller.startSleepTimer(const Duration(minutes: 15));
                    } else if (rem.inMinutes < 20) {
                      controller.startSleepTimer(const Duration(minutes: 30));
                    } else if (rem.inMinutes < 45) {
                      controller.startSleepTimer(const Duration(minutes: 60));
                    } else {
                      controller.cancelSleepTimer();
                    }
                  },
                  child: Text(
                    controller.sleepTimerRemaining == null
                        ? 'Sleep'
                        : 'Sleep ${(controller.sleepTimerRemaining!.inSeconds / 60).ceil()}m',
                  ),
                ),
              ],
            ),
          ],
        ),
    );
  }
}

class _TransportIconButton extends StatefulWidget {
  const _TransportIconButton({
    required this.size,
    required this.semanticLabel,
    required this.tint,
    required this.icon,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final double size;
  final String semanticLabel;
  final Color tint;
  final Widget icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<_TransportIconButton> createState() => _TransportIconButtonState();
}

class _TransportIconButtonState extends State<_TransportIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap?.call();
        },
        onLongPress: widget.onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _pressed
                ? widget.tint.withValues(alpha: 0.12)
                : const Color(0x00000000),
          ),
          alignment: Alignment.center,
          child: widget.icon,
        ),
      ),
    );
  }
}
