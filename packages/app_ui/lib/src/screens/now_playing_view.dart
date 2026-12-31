import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:app_ui/src/haptics.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/playback_seek_preview.dart';
import 'package:app_ui/src/smoothed_progress.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:app_ui/src/widgets/back_inlay_card.dart';
import 'package:app_ui/src/widgets/cd_spine_queue_panel.dart';
import 'package:app_ui/src/widgets/cinema_lyric_stage.dart';
import 'package:app_ui/src/widgets/device_connect_sheet.dart';
import 'package:app_ui/src/widgets/editorial_color_backdrop.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/eq_profile_dialog.dart';
import 'package:app_ui/src/widgets/jewel_case_disc_stage.dart';
import 'package:app_ui/src/widgets/lyrics_contrast_scrim.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/lyrics_provider_picker.dart';
import 'package:app_ui/src/widgets/immersive_marquee.dart';
import 'package:app_ui/src/widgets/radio_broadcast_stage.dart';
import 'package:app_ui/src/widgets/save_offline_button.dart';
import 'package:app_ui/src/widgets/signal_path_graph.dart';
import 'package:app_ui/src/widgets/signal_path_panel.dart';
import 'package:app_ui/src/widgets/solid_play_icon.dart';
import 'package:app_ui/src/widgets/squiggly_seekbar.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';
import 'package:app_ui/src/window_size_class.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:forui/forui.dart';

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

/// Computes the seek step multiplier (1x–4x) for rapid consecutive edge-seek
/// double-taps in the same direction within 900 ms.
int nextSeekMultiplier({
  required int currentMultiplier,
  required int lastDirection,
  required int nextDirection,
  required DateTime lastTapAt,
  required DateTime now,
}) {
  if (nextDirection == lastDirection &&
      now.difference(lastTapAt) <= const Duration(milliseconds: 900)) {
    return (currentMultiplier + 1).clamp(1, 4);
  }
  return 1;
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
    this.onOpenAlbum,
    this.onOpenArtist,
    this.liteMode = false,
    this.openQueueOnInit = false,
    this.onBackdropBuildForTest,
    this.onExportFramePng,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onClose;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;
  final void Function(String artistName, List<Track> tracks)? onOpenArtist;
  final bool liteMode;
  final bool openQueueOnInit;
  final VoidCallback? onBackdropBuildForTest;
  final Future<void> Function(Uint8List pngBytes, Track track)?
  onExportFramePng;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView>
    with TickerProviderStateMixin {
  bool _showRemaining = false;
  bool _playPressed = false;
  Timer? _edgeSeekTimer;

  /// Drag-to-dismiss offset. Using a [ValueNotifier] means drag frames
  /// repaint only the Transform/ClipRRect subtree — the entire screen tree
  /// is NOT rebuilt every frame during the drag gesture.
  final ValueNotifier<double> _dragOffsetY = ValueNotifier<double>(0);
  String? _lastTrackId;
  String? _prefetchedArtworkTrackId;
  int _lastQueueIndex = -1;
  Track? _dislikedPromptTrack;
  late final PageController _artPageController;
  Timer? _undoTimer;
  bool _immersiveLyrics = false;
  bool _mobileLyricsOpen = false;
  bool _showLyrics = false;
  bool _showQueue = false;
  bool _showInfo = false;
  bool _showFullLyricsOverlay = false;
  bool _chromeVisible = true;
  Timer? _idleFadeTimer;
  Timer? _exportToastTimer;
  String? _exportStatusMessage;
  final GlobalKey _posterBoundaryKey = GlobalKey();
  double _lyricsTextSize = 1.0;

  /// Shared scrub position so lyrics + clocks track the finger live while the
  /// waveform seekbar is dragged, without mutating controller playback state.
  final PlaybackSeekPreview _seekPreview = PlaybackSeekPreview();
  late final SmoothedProgress _smoothedProgress;

  /// Lyrics only need a fresh position when the karaoke line/word can change.
  /// Pushing every 60 fps frame rebuilds the full lyric list and floods the
  /// Android compositor, so this is throttled to ~12 fps while clocks and the
  /// waveform keep their 60 fps leaf repaints.
  final ValueNotifier<Duration> _lyricsPosition = ValueNotifier<Duration>(
    Duration.zero,
  );

  PlayerController get controller => widget.controller;
  VoidCallback? get onClose => widget.onClose;
  bool get liteMode => widget.liteMode;

  @override
  void initState() {
    super.initState();
    final maxPage = math.max(0, controller.queue.tracks.length - 1);
    final initialPage = controller.queue.currentIndex.clamp(0, maxPage);
    _artPageController = PageController(initialPage: initialPage);
    _smoothedProgress = SmoothedProgress(vsync: this);
    _smoothedProgress.addListener(_pushLyricsPosition);
    _seekPreview.addListener(_syncSeekToLyrics);
    controller.addListener(_syncTrackPage);
    controller.playbackListenable.addListener(_syncProgress);
    _syncTrackPage();
    _syncProgress();
    _armIdleFadeTimer();
    if (widget.openQueueOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          showUpNextQueueSheet(
            context: context,
            controller: controller,
            onOpenAlbum: widget.onOpenAlbum,
          ),
        );
      });
    }
  }

  void _syncSeekToLyrics() {
    final preview = _seekPreview.value;
    _lyricsPosition.value = preview ?? _smoothedProgress.compensatedPosition;
  }

  /// Coalesces high-frequency playhead updates into ~12 fps lyric rebuilds,
  /// using the display-latency-compensated position.
  void _pushLyricsPosition() {
    final next = _smoothedProgress.compensatedPosition;
    if ((next - _lyricsPosition.value).abs() <
        const Duration(milliseconds: 80)) {
      return;
    }
    final phase = WidgetsBinding.instance.schedulerPhase;
    final building =
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
    if (building) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final compensated = _smoothedProgress.compensatedPosition;
        if ((compensated - _lyricsPosition.value).abs() >=
            const Duration(milliseconds: 80)) {
          _lyricsPosition.value = compensated;
        }
      });
      return;
    }
    _lyricsPosition.value = next;
  }

  void _syncTrackPage() {
    if (!mounted) return;
    final current = controller.currentTrack;
    final newIdx = controller.queue.currentIndex;
    if (current != null && current.id != _lastTrackId) {
      _lastTrackId = current.id;
      _lastQueueIndex = newIdx;
      _seekPreview.cancel();
    } else if (newIdx != _lastQueueIndex) {
      _lastQueueIndex = newIdx;
    }
    if (newIdx >= 0 &&
        _artPageController.positions.length == 1 &&
        _artPageController.page?.round() != newIdx) {
      final disableAnims =
          mounted && MediaQuery.maybeDisableAnimationsOf(context) == true;
      if (disableAnims || liteMode) {
        _artPageController.jumpToPage(newIdx);
      } else {
        unawaited(
          _artPageController.animateToPage(
            newIdx,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
    _syncProgress();
  }

  void _syncProgress() {
    final playback = controller.playback;
    final duration = controller.currentTrack?.duration ?? playback.duration;
    _seekPreview.resolveIfReached(playback.position);
    _smoothedProgress.sync(
      position: playback.position,
      duration: duration,
      speed: controller.dspProfile.playbackSpeed,
      isPlaying: playback.isPlaying,
    );
    _maybePrecacheNextArtwork(playback.position, duration);
  }

  void _maybePrecacheNextArtwork(Duration position, Duration duration) {
    if (!mounted || duration <= Duration.zero) return;
    final remaining = duration - position;
    if (remaining <= Duration.zero || remaining > const Duration(seconds: 6)) {
      return;
    }
    final queue = controller.queue;
    final nextIdx = queue.currentIndex + 1;
    if (nextIdx < 0 || nextIdx >= queue.tracks.length) return;
    final nextTrack = queue.tracks[nextIdx];
    if (_prefetchedArtworkTrackId == nextTrack.id) return;
    _prefetchedArtworkTrackId = nextTrack.id;
    final artUri =
        controller.resolvedArtworkUri(nextTrack) ??
        controller.resolvedThumbnailUri(nextTrack);
    unawaited(TrackArtwork.precache(context, artUri, size: 320));
  }

  @override
  void didUpdateWidget(NowPlayingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller
        ..removeListener(_syncTrackPage)
        ..playbackListenable.removeListener(_syncProgress);
      controller
        ..addListener(_syncTrackPage)
        ..playbackListenable.addListener(_syncProgress);
    }
    _syncTrackPage();
  }

  @override
  void dispose() {
    _idleFadeTimer?.cancel();
    _exportToastTimer?.cancel();
    _undoTimer?.cancel();
    _edgeSeekTimer?.cancel();
    _dragOffsetY.dispose();
    controller
      ..removeListener(_syncTrackPage)
      ..playbackListenable.removeListener(_syncProgress);
    _artPageController.dispose();
    _seekPreview.dispose();
    _smoothedProgress
      ..removeListener(_pushLyricsPosition)
      ..dispose();
    _lyricsPosition.dispose();
    super.dispose();
  }

  void _handleDislike(Track track) {
    controller.dontRecommendTrack(track);
    setState(() => _dislikedPromptTrack = track);
  }

  @override
  Widget build(BuildContext context) {
    final track = controller.currentTrack;
    if (track == null) {
      return const Center(child: Text('No track loaded'));
    }

    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final layoutClass = consoleLayoutClassFor(size);
    final isCompactLandscape =
        layoutClass == ConsoleLayoutClass.compactLandscape;
    final sizeClass = windowSizeClassFor(width);
    final isLandscape =
        size.width > size.height && size.height < 540 && size.width >= 520;
    final shortLandscape = isLandscape && size.height < 520;
    final wide =
        !isCompactLandscape &&
        (sizeClass == WindowSizeClass.expanded ||
            sizeClass == WindowSizeClass.large ||
            sizeClass == WindowSizeClass.extraLarge ||
            isLandscape);
    // dragFraction/dragScale/dragRadius are computed inside the
    // ValueListenableBuilder below so drag frames repaint only the
    // transform subtree, not the entire widget tree.

    final colors = context.theme.colors;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final wideOrLandscape = isCompactLandscape || wide;
    final compactDeck = isCompactLandscape || shortLandscape;

    final Widget posterBody = wideOrLandscape
        ? _directorsCutPoster(
            context,
            track,
            isCompactLandscape: isCompactLandscape,
            shortLandscape: shortLandscape,
          )
        : _portraitLyricReel(context, track);

    final Widget surface = MouseRegion(
      onHover: (_) => _wakeChrome(),
      child: Listener(
        onPointerDown: (_) => _wakeChrome(),
        child: Stack(
          children: [
            Positioned.fill(
              child: KeyedSubtree(
                key: const Key('cinema_poster_capture_root'),
                child: RepaintBoundary(
                  key: _posterBoundaryKey,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _BackdropHost(
                          controller: controller,
                          fallbackPrimary: colors.primary,
                          onBuildForTest: widget.onBackdropBuildForTest,
                        ),
                      ),
                      SafeArea(
                        child: Column(
                          children: [
                            if (!isCompactLandscape && !shortLandscape)
                              const SizedBox(height: 52),
                            Expanded(child: posterBody),
                            SizedBox(
                              height: compactDeck
                                  ? 124
                                  : (wideOrLandscape ? 222 : 246),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isCompactLandscape && !shortLandscape)
                    _topBar(context, track)
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Row(
                        children: [
                          if (onClose != null)
                            FButton.icon(
                              key: const Key('now_playing_close_button'),
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: onClose,
                              child: const Icon(
                                FLucideIcons.chevronDown,
                                size: 18,
                              ),
                            ),
                          const Spacer(),
                          FButton.icon(
                            key: const Key('open_tools_sheet'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () =>
                                _openAudioAndDetailsSheet(context, track),
                            child: const Icon(
                              FLucideIcons.slidersHorizontal,
                              size: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child:
                        (!wideOrLandscape &&
                            (_showFullLyricsOverlay || _showQueue))
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _compactTrayHeader(context, track),
                                Expanded(
                                  child: _showFullLyricsOverlay
                                      ? _lyricsPanel(context)
                                      : CdSpineQueuePanel(
                                          controller: controller,
                                          accentColor: tint,
                                        ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      compactDeck ? 4 : 10,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 740),
                        child: _cinemaFloatingChrome(
                          context,
                          track,
                          isDesktopDual: !isCompactLandscape && wideOrLandscape,
                          compact: compactDeck || !wideOrLandscape,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (wideOrLandscape && _showQueue)
              Positioned(
                left: 16,
                top: 44,
                bottom: 16,
                width: math.min(340, MediaQuery.sizeOf(context).width * 0.42),
                child: DecoratedBox(
                  key: const Key('desktop_now_playing_queue_panel'),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13151A).withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Up Next',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            FButton.icon(
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: () => setState(() => _showQueue = false),
                              child: const Icon(FLucideIcons.x, size: 15),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: CdSpineQueuePanel(
                          controller: controller,
                          accentColor: tint,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (wideOrLandscape && _showFullLyricsOverlay)
              Positioned(
                right: 16,
                top: 44,
                bottom: 16,
                width: math.min(380, MediaQuery.sizeOf(context).width * 0.45),
                child: DecoratedBox(
                  key: const Key('cinema_full_lyrics_drawer'),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13151A).withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Full Lyrics',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            FButton.icon(
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress: () => setState(
                                () => _showFullLyricsOverlay = false,
                              ),
                              child: const Icon(FLucideIcons.x, size: 15),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _lyricsPanel(context)),
                    ],
                  ),
                ),
              ),
            if (_exportStatusMessage != null)
              Positioned(
                top: 56,
                left: 24,
                right: 24,
                child: Center(
                  child: Container(
                    key: const Key('cinema_export_status_toast'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1E26),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      _exportStatusMessage!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.foreground,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape && onClose != null) {
          onClose!();
          return KeyEventResult.handled;
        }
        final focusCtx = FocusManager.instance.primaryFocus?.context;
        final inInput =
            focusCtx != null &&
            (focusCtx.widget is EditableText ||
                focusCtx.findAncestorWidgetOfExactType<EditableText>() != null);
        if (inInput) return KeyEventResult.ignored;
        final isShift = HardwareKeyboard.instance.isShiftPressed;
        if (!isShift && event.logicalKey == LogicalKeyboardKey.space) {
          unawaited(controller.togglePlay());
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyM) {
          controller.toggleMute();
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyL) {
          _toggleLyricsMode(isDesktopDual: width >= 1280);
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyQ) {
          _toggleQueueMode(isDesktopDual: width >= 1280);
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyI) {
          _toggleInfoMode(isDesktopDual: width >= 1280);
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyC) {
          _toggleChromeVisibility();
          return KeyEventResult.handled;
        }
        if (!isShift && event.logicalKey == LogicalKeyboardKey.keyG) {
          final current = controller.currentTrack ?? track;
          final idx = _activeLyricIndex(current);
          if (idx != null) {
            unawaited(controller.toggleGoldenLine(current.id, idx));
          }
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          final target =
              controller.playback.position - const Duration(seconds: 5);
          unawaited(
            controller.seek(target.isNegative ? Duration.zero : target),
          );
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          final duration = controller.currentTrack?.duration ?? Duration.zero;
          final target =
              controller.playback.position + const Duration(seconds: 5);
          unawaited(
            controller.seek(
              duration > Duration.zero && target > duration ? duration : target,
            ),
          );
          return KeyEventResult.handled;
        }
        if (isShift && event.logicalKey == LogicalKeyboardKey.arrowUp) {
          controller.setVolume((controller.volume + 0.05).clamp(0.0, 1.0));
          return KeyEventResult.handled;
        }
        if (isShift && event.logicalKey == LogicalKeyboardKey.arrowDown) {
          controller.setVolume((controller.volume - 0.05).clamp(0.0, 1.0));
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: (!wide && onClose != null)
          ? GestureDetector(
              onVerticalDragUpdate: (details) {
                _dragOffsetY.value = (_dragOffsetY.value + details.delta.dy)
                    .clamp(0.0, size.height);
              },
              onVerticalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (_dragOffsetY.value > size.height * 0.28 || velocity > 650) {
                  _dragOffsetY.value = 0;
                  onClose?.call();
                } else {
                  _dragOffsetY.value = 0;
                }
              },
              onVerticalDragCancel: () => _dragOffsetY.value = 0,
              child: ValueListenableBuilder<double>(
                valueListenable: _dragOffsetY,
                builder: (context, offset, _) {
                  final dragFraction = size.height > 0
                      ? (offset / size.height).clamp(0.0, 1.0)
                      : 0.0;
                  final dragScale = 1.0 - (dragFraction * 0.04);
                  final dragRadius = dragFraction * 24.0;
                  return Transform.translate(
                    offset: Offset(0, offset * 0.45),
                    child: Transform.scale(
                      scale: dragScale,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(dragRadius),
                        child: surface,
                      ),
                    ),
                  );
                },
              ),
            )
          : surface,
    );
  }

  Widget _topBar(BuildContext context, Track track) {
    final colors = context.theme.colors;
    final isCompactPortrait = MediaQuery.sizeOf(context).width < 600;
    final leftPad = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS
        ? 76.0
        : 12.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(leftPad, 8, 12, 0),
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
                GestureDetector(
                  key: const Key('now_playing_album_tap'),
                  behavior: HitTestBehavior.opaque,
                  onTap:
                      track.album != null &&
                          track.album!.trim().isNotEmpty &&
                          widget.onOpenAlbum != null
                      ? () {
                          final albumTitle = track.album!.trim();
                          final albumTracks = controller.tracksForAlbum(
                            albumTitle,
                          );
                          widget.onOpenAlbum!(
                            albumTitle,
                            albumTracks.isEmpty ? [track] : albumTracks,
                          );
                        }
                      : null,
                  child: Text(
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
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isCompactPortrait) ...[
                SizedBox(
                  width: 40,
                  height: 44,
                  child: FButton.icon(
                    key: const Key('open_queue_sheet'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () => showUpNextQueueSheet(
                      context: context,
                      controller: controller,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    child: const Icon(FLucideIcons.listMusic, size: 17),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 44,
                  child: FButton.icon(
                    key: const Key('open_tools_sheet'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () => _openAudioAndDetailsSheet(context, track),
                    child: const Icon(FLucideIcons.slidersHorizontal, size: 17),
                  ),
                ),
                SizedBox(
                  width: 40,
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
              SizedBox(
                width: 44,
                height: 44,
                child: FButton.icon(
                  key: const Key('now_playing_more_button'),
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.sm,
                  onPress: () => showTrackActionSheet(
                    context,
                    controller: controller,
                    track: track,
                    onOpenAlbum: widget.onOpenAlbum,
                  ),
                  child: const Icon(FLucideIcons.ellipsisVertical, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _armIdleFadeTimer() {
    _idleFadeTimer?.cancel();
    if (_showQueue || _showFullLyricsOverlay || _showInfo) {
      return;
    }
    _idleFadeTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (_showQueue || _showFullLyricsOverlay || _showInfo) return;
      setState(() => _chromeVisible = false);
    });
  }

  void _wakeChrome() {
    if (!_chromeVisible && mounted) {
      setState(() => _chromeVisible = true);
    }
    _armIdleFadeTimer();
  }

  void _toggleChromeVisibility() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) {
      _armIdleFadeTimer();
    } else {
      _idleFadeTimer?.cancel();
    }
  }

  int? _activeLyricIndex(Track track) {
    final lyrics = controller.currentLyrics;
    if (lyrics == null || lyrics.lines.isEmpty) return null;
    final pos = _lyricsPosition.value + controller.lyricOffset;
    var active = 0;
    for (var i = 0; i < lyrics.lines.length; i++) {
      if (lyrics.lines[i].start <= pos) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _showExportToast(String message) {
    _exportToastTimer?.cancel();
    if (!mounted) return;
    setState(() => _exportStatusMessage = message);
    _exportToastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _exportStatusMessage = null);
      }
    });
  }

  Future<void> _saveFramePng(Track track) async {
    try {
      var boundary =
          _posterBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      if (boundary.debugNeedsPaint) {
        await WidgetsBinding.instance.endOfFrame;
        boundary =
            _posterBoundaryKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary == null || boundary.debugNeedsPaint) {
          controller.logger.warning(
            'Cinema frame capture skipped: boundary not painted yet',
          );
          _showExportToast('Frame not ready yet');
          return;
        }
      }
      final longEdge = boundary.hasSize
          ? math.max(boundary.size.width, boundary.size.height)
          : 1080.0;
      final pixelRatio = longEdge > 0
          ? (2160.0 / longEdge).clamp(1.0, 3.0)
          : 2.0;

      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final ByteData? byteData;
      try {
        byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (byteData == null) {
        controller.logger.warning(
          'Cinema frame capture returned null PNG bytes for "${track.title}"',
        );
        _showExportToast('Could not encode frame');
        return;
      }
      final bytes = byteData.buffer.asUint8List();
      if (widget.onExportFramePng != null) {
        await widget.onExportFramePng!(bytes, track);
        _showExportToast('Saved frame (${(bytes.length / 1024).round()} KB)');
      } else {
        final resultMsg = await controller.saveFramePng(bytes, track);
        if (resultMsg != null && resultMsg.isNotEmpty) {
          _showExportToast(resultMsg);
        }
      }
    } catch (e, st) {
      controller.logger.warning('Cinema frame capture failed: $e');
      controller.logger.debug('$st');
      _showExportToast('Could not save frame');
    }
  }

  Future<void> _openPersonalNoteDialog(
    BuildContext context,
    Track track,
  ) async {
    final textController = TextEditingController(
      text: controller.personalNoteFor(track.id) ?? '',
    );
    await showFDialog<void>(
      context: context,
      builder: (dialogContext, style, animation) => FDialog(
        animation: animation,
        builder: (ctx, dialogStyle) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Personal Liner Note',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              FTextField(
                control: FTextFieldControl.managed(controller: textController),
                hint: 'e.g. Rainy drive home, late-night loop...',
                maxLines: 3,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FButton(
                    variant: FButtonVariant.ghost,
                    onPress: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FButton(
                    onPress: () {
                      unawaited(
                        controller.setPersonalNote(
                          track.id,
                          textController.text,
                        ),
                      );
                      Navigator.of(dialogContext).pop();
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    textController.dispose();
  }

  String _formatFirstHeard(DateTime dt) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    return 'First heard $m ${dt.year}';
  }

  Widget _archiveWhisperRow(
    BuildContext context,
    Track track, {
    bool compact = false,
  }) {
    final colors = context.theme.colors;
    final playCount = controller.playCountFor(track.id);
    final firstHeard = controller.firstHeardAtFor(track.id);
    final genreLabel = (track.genre != null && track.genre!.trim().isNotEmpty)
        ? track.genre!.trim()
        : 'Music';
    final badge = _dapBadgeText(track);

    final cleanArtist = MetadataCleaner.clean(track.artist);
    return Row(
      children: [
        Expanded(
          child: Text(
            '$genreLabel · $cleanArtist',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: colors.mutedForeground,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (firstHeard != null && !compact) ...[
          Text(
            _formatFirstHeard(firstHeard),
            style: TextStyle(
              fontSize: 11,
              color: colors.mutedForeground.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(width: 10),
        ],
        if (badge != null) ...[
          Flexible(
            child: GestureDetector(
              key: const Key('xray_signal_badge'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _openXRaySheet(context, track),
              child: Text(
                controller.dspProfile.bitPerfect
                    ? 'Bit-Perfect • $badge'
                    : badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.mutedForeground,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Text(
          'PLAY $playCount',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: colors.foreground.withValues(alpha: 0.78),
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _cinemaMetadataFooter(
    BuildContext context,
    Track track, {
    bool compact = false,
  }) {
    final colors = context.theme.colors;
    final note = controller.personalNoteFor(track.id);
    final cleanTitle = MetadataCleaner.clean(track.title);
    final cleanArtist = MetadataCleaner.clean(track.artist);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TrackArtwork(
                uri: controller.resolvedThumbnailUri(track),
                size: compact ? 38 : 44,
                borderRadius: 8,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ImmersiveMarquee(
                    text: cleanTitle,
                    fadeColor: const Color(0xFF0A0B0E),
                    style: TextStyle(
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.w700,
                      color: colors.foreground,
                    ),
                  ),
                  _ClickableArtistsLine(
                    rawArtist: cleanArtist,
                    note: note,
                    compact: compact,
                    onTapArtist: (artistName) {
                      final artistTracks = controller.tracksForArtist(
                        artistName,
                      );
                      final resolvedTracks = artistTracks.isEmpty
                          ? [track]
                          : artistTracks;
                      if (widget.onOpenArtist != null) {
                        widget.onOpenArtist!(artistName, resolvedTracks);
                        return;
                      }
                      Navigator.of(context).push(
                        StudioPageRoute<void>(
                          origin: StudioPageRoute.originFromContext(context),
                          builder: (_) => ArtistView(
                            controller: controller,
                            artistName: artistName,
                            tracks: resolvedTracks,
                            onOpenAlbum: widget.onOpenAlbum,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            if (compact) ...[
              FButton.icon(
                key: const Key('now_playing_like_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => controller.toggleFavorite(track),
                child: Icon(
                  FLucideIcons.thumbsUp,
                  size: 16,
                  color: controller.isFavorite(track.id)
                      ? colors.primary
                      : colors.mutedForeground,
                ),
              ),
              FButton.icon(
                key: const Key('now_playing_dislike_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => _handleDislike(track),
                child: Icon(
                  FLucideIcons.thumbsDown,
                  size: 16,
                  color: controller.isDisliked(track.id)
                      ? colors.destructive
                      : colors.mutedForeground,
                ),
              ),
              if (track.sourceId != 'local' && !track.isLiveStream)
                _downloadActionButton(track, colors, compact: true),
            ],
          ],
        ),
        if (!compact) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('now_playing_action_group'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF13151A).withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF242832)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 48,
                  height: 44,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => controller.toggleFavorite(track),
                    child: Center(
                      child: FButton.icon(
                        key: const Key('now_playing_like_btn'),
                        variant: FButtonVariant.ghost,
                        size: FButtonSizeVariant.sm,
                        onPress: () => controller.toggleFavorite(track),
                        child: Icon(
                          FLucideIcons.thumbsUp,
                          size: 18,
                          color: controller.isFavorite(track.id)
                              ? colors.primary
                              : colors.mutedForeground,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  height: 44,
                  child: FButton.icon(
                    key: const Key('now_playing_dislike_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () => _handleDislike(track),
                    child: Icon(
                      FLucideIcons.thumbsDown,
                      size: 18,
                      color: controller.isDisliked(track.id)
                          ? colors.destructive
                          : colors.mutedForeground,
                    ),
                  ),
                ),
                if (track.sourceId != 'local' && !track.isLiveStream)
                  SizedBox(
                    width: 48,
                    height: 44,
                    child: _downloadActionButton(track, colors, compact: false),
                  ),
                SizedBox(
                  width: 48,
                  height: 44,
                  child: FButton.icon(
                    key: const Key('cinema_note_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.sm,
                    onPress: () => _openPersonalNoteDialog(context, track),
                    child: Icon(
                      FLucideIcons.notebookPen,
                      size: 17,
                      color: colors.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!compact &&
            controller.queue.currentIndex + 1 <
                controller.queue.tracks.length) ...[
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final nextTrack =
                  controller.queue.tracks[controller.queue.currentIndex + 1];
              return GestureDetector(
                key: const Key('now_playing_up_next_peek'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  controller.next();
                },
                child: Row(
                  children: [
                    TrackArtwork(
                      uri: controller.resolvedThumbnailUri(nextTrack),
                      size: 18,
                      borderRadius: 4,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Up Next: ${MetadataCleaner.clean(nextTrack.title)} · ${MetadataCleaner.clean(nextTrack.artist)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.mutedForeground.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    Icon(
                      FLucideIcons.chevronRight,
                      size: 13,
                      color: colors.mutedForeground.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
        if (_dislikedPromptTrack?.id == track.id) ...[
          const SizedBox(height: 8),
          FAlert(
            key: const Key('dislike_previous_prompt'),
            icon: const Icon(FLucideIcons.thumbsDown),
            title: const Text('Disliked this track'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Go back to the previous song?'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FButton(
                      key: const Key('dislike_go_previous_btn'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () {
                        setState(() => _dislikedPromptTrack = null);
                        controller.previous();
                      },
                      child: const Text('Previous Song'),
                    ),
                    FButton(
                      key: const Key('dislike_skip_next_btn'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: FButtonVariant.outline,
                      onPress: () {
                        setState(() => _dislikedPromptTrack = null);
                        controller.next();
                      },
                      child: const Text('Skip Next'),
                    ),
                    FButton(
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: FButtonVariant.ghost,
                      onPress: () =>
                          setState(() => _dislikedPromptTrack = null),
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _downloadActionButton(
    Track track,
    FColors colors, {
    required bool compact,
  }) {
    final dlProg = controller.downloadProgressFor(track.id);
    final isDl = controller.isTrackDownloaded(track.id);
    if (dlProg != null) {
      return Center(
        child: Padding(
          key: const Key('np_download_track_btn'),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: DownloadProgressRing(
            progress: dlProg,
            size: compact ? 15 : 17,
            color: colors.primary,
          ),
        ),
      );
    }
    return FButton.icon(
      key: const Key('np_download_track_btn'),
      variant: FButtonVariant.ghost,
      size: compact ? FButtonSizeVariant.xs : FButtonSizeVariant.sm,
      onPress: isDl ? null : () => unawaited(controller.downloadTrack(track)),
      child: Icon(
        isDl ? FLucideIcons.circleCheck : FLucideIcons.download,
        size: compact ? 15 : 17,
        color: isDl ? colors.primary : colors.mutedForeground,
      ),
    );
  }

  Widget _cinemaFloatingChrome(
    BuildContext context,
    Track track, {
    required bool isDesktopDual,
    bool compact = false,
  }) {
    final colors = context.theme.colors;
    return AnimatedOpacity(
      key: const Key('cinema_chrome_overlay'),
      opacity: _chromeVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: IgnorePointer(
        ignoring: !_chromeVisible,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            compact ? 6 : 16,
            compact ? 4 : 8,
            compact ? 6 : 16,
            compact ? 4 : 10,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0B0E).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border.withValues(alpha: 0.75)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListenableBuilder(
                listenable: Listenable.merge([
                  controller.trackListenable,
                  controller.playbackListenable,
                  controller.queueListenable,
                  controller.bookmarksListenable,
                ]),
                builder: (context, _) {
                  final current = controller.currentTrack ?? track;
                  return _transport(
                    context,
                    controller.playback,
                    current,
                    showUtilityPills: false,
                  );
                },
              ),
              SizedBox(height: compact ? 2 : 6),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  _panelToggleBar(context, isDesktopDual: isDesktopDual),
                  if (MediaQuery.sizeOf(context).width < 600) ...[
                    FButton.icon(
                      key: const Key('open_queue_sheet'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => showUpNextQueueSheet(
                        context: context,
                        controller: controller,
                        onOpenAlbum: widget.onOpenAlbum,
                      ),
                      child: const Icon(FLucideIcons.listMusic, size: 15),
                    ),
                    FButton.icon(
                      key: const Key('open_tools_sheet'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => _openAudioAndDetailsSheet(context, track),
                      child: const Icon(
                        FLucideIcons.slidersHorizontal,
                        size: 15,
                      ),
                    ),
                    FButton.icon(
                      key: const Key('start_radio_button'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => controller.startRadio(),
                      child: const Icon(FLucideIcons.radio, size: 15),
                    ),
                  ],
                  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
                    FButton.icon(
                      key: const Key('now_playing_airplay_btn'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () {
                        unawaited(
                          const MethodChannel('spindle/ios_audio_session')
                              .invokeMethod<void>('showAirPlayPicker')
                              .catchError((_) {}),
                        );
                      },
                      child: const Icon(FLucideIcons.cast, size: 15),
                    ),
                  FButton(
                    key: const Key('sleep_timer_pill'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: controller.sleepTimerRemaining != null
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    onPress: () {
                      if (controller.sleepTimerRemaining != null) {
                        controller.cancelSleepTimer();
                      } else {
                        controller.startSleepTimer(const Duration(minutes: 15));
                      }
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(FLucideIcons.moon, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          controller.sleepTimerRemaining != null
                              ? _formatDuration(controller.sleepTimerRemaining!)
                              : 'Sleep',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  FButton.icon(
                    key: const Key('cinema_save_frame_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () => unawaited(_saveFramePng(track)),
                    child: const Icon(FLucideIcons.camera, size: 15),
                  ),
                  if (isDesktopDual)
                    _InlineVolumeControl(controller: controller),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _directorsCutPoster(
    BuildContext context,
    Track track, {
    required bool isCompactLandscape,
    required bool shortLandscape,
  }) {
    final colors = context.theme.colors;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final compactDeck = isCompactLandscape || shortLandscape;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        compactDeck ? 4 : 8,
        16,
        compactDeck ? 4 : 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _archiveWhisperRow(context, track, compact: isCompactLandscape),
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 56,
                  child: Center(
                    child: SingleChildScrollView(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          controller.trackListenable,
                          controller.lyricsListenable,
                          controller.archiveMetaListenable,
                        ]),
                        builder: (context, _) {
                          final current = controller.currentTrack ?? track;
                          return CinemaLyricStage(
                            lyrics: controller.currentLyrics,
                            positionListenable: _lyricsPosition,
                            seekPreviewListenable: _seekPreview,
                            lyricOffset: controller.lyricOffset,
                            trackDuration: current.duration,
                            accentColor: tint,
                            moodSpec: controller.lyricVideoMoodFor(current),
                            textAlign: TextAlign.left,
                            fontSize: isCompactLandscape ? 16.5 : 27.0,
                            goldenLineIndex: controller.goldenLineIndexFor(
                              current.id,
                            ),
                            onToggleGoldenLine: (idx) => unawaited(
                              controller.toggleGoldenLine(current.id, idx),
                            ),
                            onCreateLyricPosterCard: (_) =>
                                unawaited(_saveFramePng(current)),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 44,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final discSize = math
                          .min((box.maxWidth - 16) / 1.12, box.maxHeight - 8)
                          .clamp(92.0, 340.0);
                      return Center(
                        child: track.isLiveStream
                            ? RadioBroadcastStage(
                                stationId: track.id,
                                stationTitle: track.title,
                                size: discSize,
                                isPlaying: controller.isPlaying,
                                accentColor: tint,
                                artworkUri: controller.resolvedArtworkUri(
                                  track,
                                ),
                                thumbnailUri: controller.resolvedThumbnailUri(
                                  track,
                                ),
                                bitrateKbps: track.bitrate,
                                format: track.format,
                              )
                            : _jewelCaseStage(context, track, size: discSize),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (!compactDeck) ...[
            const SizedBox(height: 6),
            _cinemaMetadataFooter(context, track, compact: isCompactLandscape),
          ],
        ],
      ),
    );
  }

  Widget _portraitLyricReel(BuildContext context, Track track) {
    final colors = context.theme.colors;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, 4, narrow ? 10 : 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _archiveWhisperRow(context, track, compact: true),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stageDisc = _showInfo
                    ? math
                          .min(
                            constraints.maxWidth * 0.78,
                            math.max(120.0, constraints.maxHeight - 24),
                          )
                          .clamp(120.0, 290.0)
                    : math
                          .min(constraints.maxWidth * 0.44, 168.0)
                          .clamp(96.0, 168.0);
                return Stack(
                  children: [
                    if (_showInfo)
                      Center(
                        child: _jewelCaseStage(context, track, size: stageDisc),
                      )
                    else ...[
                      Positioned(
                        top: 0,
                        right: -12,
                        child: track.isLiveStream
                            ? RadioBroadcastStage(
                                stationId: track.id,
                                stationTitle: track.title,
                                size: stageDisc,
                                isPlaying: controller.isPlaying,
                                accentColor: tint,
                                artworkUri: controller.resolvedArtworkUri(
                                  track,
                                ),
                                thumbnailUri: controller.resolvedThumbnailUri(
                                  track,
                                ),
                                bitrateKbps: track.bitrate,
                                format: track.format,
                              )
                            : _jewelCaseStage(context, track, size: stageDisc),
                      ),
                      Positioned.fill(
                        top: math.min(
                          stageDisc * 0.56,
                          constraints.maxHeight * 0.22,
                        ),
                        child: Center(
                          child: SingleChildScrollView(
                            child: ListenableBuilder(
                              listenable: Listenable.merge([
                                controller.trackListenable,
                                controller.lyricsListenable,
                                controller.archiveMetaListenable,
                              ]),
                              builder: (context, _) {
                                final current =
                                    controller.currentTrack ?? track;
                                return CinemaLyricStage(
                                  lyrics: controller.currentLyrics,
                                  positionListenable: _lyricsPosition,
                                  seekPreviewListenable: _seekPreview,
                                  lyricOffset: controller.lyricOffset,
                                  trackDuration: current.duration,
                                  accentColor: tint,
                                  moodSpec: controller.lyricVideoMoodFor(
                                    current,
                                  ),
                                  textAlign: TextAlign.left,
                                  fontSize: 20.0,
                                  goldenLineIndex: controller
                                      .goldenLineIndexFor(current.id),
                                  onToggleGoldenLine: (idx) => unawaited(
                                    controller.toggleGoldenLine(
                                      current.id,
                                      idx,
                                    ),
                                  ),
                                  onCreateLyricPosterCard: (_) =>
                                      unawaited(_saveFramePng(current)),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          if (!_showFullLyricsOverlay && !_showQueue) ...[
            const SizedBox(height: 6),
            _cinemaMetadataFooter(
              context,
              track,
              compact: MediaQuery.sizeOf(context).height < 520,
            ),
          ],
        ],
      ),
    );
  }

  void _toggleLyricsMode({required bool isDesktopDual}) {
    setState(() {
      _showFullLyricsOverlay = !_showFullLyricsOverlay;
      _showLyrics = _showFullLyricsOverlay;
      _mobileLyricsOpen = _showFullLyricsOverlay;
      if (!isDesktopDual && _showFullLyricsOverlay) {
        _showQueue = false;
        _showInfo = false;
      }
      _wakeChrome();
    });
  }

  void _toggleQueueMode({required bool isDesktopDual}) {
    setState(() {
      _showQueue = !_showQueue;
      if (!isDesktopDual && _showQueue) {
        _showLyrics = false;
        _mobileLyricsOpen = false;
        _showFullLyricsOverlay = false;
        _showInfo = false;
      }
      _wakeChrome();
    });
  }

  void _toggleInfoMode({required bool isDesktopDual}) {
    setState(() {
      _showInfo = !_showInfo;
      if (!isDesktopDual && _showInfo) {
        _showLyrics = false;
        _mobileLyricsOpen = false;
        _showFullLyricsOverlay = false;
        _showQueue = false;
      }
      _wakeChrome();
    });
  }

  Widget _jewelCaseStage(
    BuildContext context,
    Track track, {
    required double size,
  }) {
    final colors = context.theme.colors;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    return JewelCaseDiscStage(
      key: ValueKey('hero_stage:${track.sourceId}:${track.id}'),
      trackId: track.id,
      sourceId: track.sourceId,
      artworkUri: controller.resolvedArtworkUri(track),
      thumbnailUri: controller.resolvedThumbnailUri(track),
      size: size,
      isPlaying: controller.isPlaying,
      accentColor: tint,
      formatLabel: track.format ?? 'FLAC',
      trackNumber: track.trackNumber ?? (controller.queue.currentIndex + 1),
      isFlippedToInfo: _showInfo,
      onTapTogglePlay: () => unawaited(controller.togglePlay()),
      onDoubleTapFavorite: () => controller.toggleFavorite(track),
      onFlickNext: () {
        HapticFeedback.lightImpact();
        controller.next();
      },
      onFlickPrevious: () {
        HapticFeedback.lightImpact();
        controller.previous();
      },
      onScrubDeltaSeconds: (deltaSec) {
        if (track.isLiveStream || track.duration <= Duration.zero) {
          return;
        }
        final delta = Duration(milliseconds: (deltaSec * 1000).round());
        final next = controller.playback.position + delta;
        final clamped = next < Duration.zero
            ? Duration.zero
            : (next > track.duration ? track.duration : next);
        unawaited(controller.seek(clamped));
      },
      backInlay: BackInlayCard(
        track: track,
        accentColor: tint,
        queueTotal: math.max(1, controller.queue.tracks.length),
        queueIndex: controller.queue.currentIndex,
        personalNote: controller.personalNoteFor(track.id),
        onEditPersonalNote: () => _openPersonalNoteDialog(context, track),
        onStartSimilarRadio: () => unawaited(controller.startRadio()),
        signalPathWidget: SignalPathGraph(
          nodes: [
            SignalPathNode(
              label: (track.format ?? 'AUDIO').toUpperCase(),
              detail: '${track.sampleRate ?? 48000} Hz',
              active: true,
            ),
            SignalPathNode(label: 'libmpv', detail: 'libmpv DSP', active: true),
            const SignalPathNode(
              label: 'Output',
              detail: 'System',
              active: true,
            ),
          ],
          accentColor: tint,
        ),
        onOpenEq: () => _openAudioAndDetailsSheet(context, track),
        onOpenXRay: () => _openXRaySheet(context, track),
        onOpenVersions: () => showTrackActionSheet(
          context,
          controller: controller,
          track: track,
          onOpenAlbum: widget.onOpenAlbum,
        ),
        onShareCard: () => showTrackActionSheet(
          context,
          controller: controller,
          track: track,
          onOpenAlbum: widget.onOpenAlbum,
        ),
      ),
    );
  }

  Widget _compactTrayHeader(BuildContext context, Track track) {
    final colors = context.theme.colors;
    return Padding(
      key: const Key('np_compact_tray_header'),
      padding: const EdgeInsets.only(bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF13151A).withValues(alpha: 0.85),
          border: Border.all(color: const Color(0xFF242832)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              ClipOval(
                child: TrackArtwork(
                  uri:
                      controller.resolvedThumbnailUri(track) ??
                      controller.resolvedArtworkUri(track),
                  size: 34,
                  borderRadius: 17,
                  colorSeed: track.id,
                ),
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
                      style: TextStyle(
                        color: colors.foreground,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      MetadataCleaner.clean(track.artist),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.mutedForeground,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              FButton.icon(
                key: const Key('close_bottom_sheet'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => setState(() {
                  _showLyrics = false;
                  _mobileLyricsOpen = false;
                  _showFullLyricsOverlay = false;
                  _showQueue = false;
                }),
                child: const Icon(FLucideIcons.x, size: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panelToggleBar(BuildContext context, {required bool isDesktopDual}) {
    final colors = context.theme.colors;
    final accent = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    Widget buildPill({
      Key? aliasKey,
      required Key pillKey,
      required IconData icon,
      required String label,
      required bool active,
      required VoidCallback onPress,
    }) {
      final pill = FButton.raw(
        key: pillKey,
        variant: FButtonVariant.ghost,
        onPress: onPress,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.22)
                : const Color(0xFF13151A).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? accent : const Color(0xFF242832),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: active ? colors.foreground : colors.mutedForeground,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isDesktopDual ? 11 : 12,
                    fontWeight: FontWeight.w700,
                    color: active ? colors.foreground : colors.mutedForeground,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (aliasKey == null) return pill;
      return KeyedSubtree(key: aliasKey, child: pill);
    }

    return Container(
      key: const Key('np_connected_bar'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF13151A).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF242832)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          buildPill(
            aliasKey: const Key('open_lyrics_sheet'),
            pillKey: const Key('np_toggle_lyrics'),
            icon: FLucideIcons.micVocal,
            label: 'Lyrics',
            active: _showLyrics || _mobileLyricsOpen,
            onPress: () => _toggleLyricsMode(isDesktopDual: isDesktopDual),
          ),
          buildPill(
            pillKey: const Key('np_toggle_queue'),
            icon: FLucideIcons.listMusic,
            label: 'Queue',
            active: _showQueue,
            onPress: () => _toggleQueueMode(isDesktopDual: isDesktopDual),
          ),
          buildPill(
            pillKey: const Key('np_toggle_info'),
            icon: FLucideIcons.disc3,
            label: 'Info',
            active: _showInfo,
            onPress: () => _toggleInfoMode(isDesktopDual: isDesktopDual),
          ),
        ],
      ),
    );
  }

  Future<void> _openAudioAndDetailsSheet(BuildContext context, Track track) {
    var parametricMode = false;
    var selectedBand = 0;

    var showSignalTab = false;

    return _openBottomSheet(
      context,
      title: 'Effects & Details',
      heightFraction: 0.72,
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final current = controller.currentTrack ?? track;
          final dsp = controller.dspProfile;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FButton(
                      variant: !showSignalTab
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.xs,
                      onPress: () => setSheetState(() => showSignalTab = false),
                      child: const Text(
                        'Equalizer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FButton(
                      variant: showSignalTab
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.xs,
                      onPress: () => setSheetState(() => showSignalTab = true),
                      child: const Text('Signal'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: !showSignalTab
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            EqPanel(
                              profile: dsp,
                              selectedPreset: controller.selectedPreset,
                              onSelectPreset: controller.applyEqPreset,
                              onBandChanged: controller.setEqBandGain,
                              onFrequencyChanged: controller.setEqBandFrequency,
                              onQChanged: controller.setEqBandQ,
                              onReset: () =>
                                  controller.applyEqPreset(EqPreset.flat),
                              parametricMode: parametricMode,
                              selectedParametricBand: selectedBand,
                              onParametricModeChanged: (v) =>
                                  setSheetState(() => parametricMode = v),
                              onParametricBandChanged: (v) =>
                                  setSheetState(() => selectedBand = v),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FButton(
                                  key: const Key('eq_profiles_sheet_btn'),
                                  size: FButtonSizeVariant.xs,
                                  mainAxisSize: MainAxisSize.min,
                                  variant: FButtonVariant.secondary,
                                  prefix: const Icon(
                                    FLucideIcons.slidersHorizontal,
                                    size: 14,
                                  ),
                                  onPress: () => EqProfileDialog.show(
                                    sheetCtx,
                                    controller,
                                  ),
                                  child: const Text('EQ Profiles'),
                                ),
                                FButton(
                                  key: const Key('device_connect_sheet_btn'),
                                  size: FButtonSizeVariant.xs,
                                  mainAxisSize: MainAxisSize.min,
                                  variant: FButtonVariant.secondary,
                                  prefix: const Icon(
                                    FLucideIcons.speaker,
                                    size: 14,
                                  ),
                                  onPress: () => DeviceConnectSheet.show(
                                    sheetCtx,
                                    controller,
                                  ),
                                  child: const Text('Output Device'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _utilityPills(sheetCtx),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SignalPathPanel(
                              controller: controller,
                              track: current,
                            ),
                            const SizedBox(height: 12),
                            FButton(
                              key: const Key('now_playing_dont_recommend'),
                              variant: FButtonVariant.outline,
                              prefix: const Icon(
                                FLucideIcons.thumbsDown,
                                size: 15,
                              ),
                              onPress: () {
                                Navigator.of(sheetCtx).pop();
                                controller.dontRecommendTrack(current);
                              },
                              child: const Text("Don't recommend"),
                            ),
                            const SizedBox(height: 14),
                            _metadata(sheetCtx, current),
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openXRaySheet(BuildContext context, Track track) {
    return _openBottomSheet(
      context,
      title: 'X-Ray • Signal Path',
      heightFraction: 0.68,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SignalPathPanel(controller: controller, track: track),
            const SizedBox(height: 12),
            _metadata(context, track),
            const SizedBox(height: 12),
            Builder(
              builder: (sheetCtx) => FButton(
                key: const Key('xray_similar_radio_button'),
                variant: FButtonVariant.secondary,
                prefix: const Icon(FLucideIcons.radio, size: 15),
                onPress: () {
                  Navigator.of(sheetCtx).pop();
                  controller.startRadio(seed: track);
                },
                child: const Text('More Like This Radio'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBottomSheet(
    BuildContext context, {
    required String title,
    required double heightFraction,
    required Widget child,
  }) {
    final colors = context.theme.colors;
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      builder: (sheetContext) => Container(
        height: MediaQuery.sizeOf(context).height * heightFraction,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  FButton.icon(
                    key: const Key('close_bottom_sheet'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () => Navigator.of(sheetContext).pop(),
                    child: const Icon(FLucideIcons.x, size: 16),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lyricsPanel(BuildContext context) {
    return StreamBuilder<bool>(
      stream: controller.lyricsIsLoading,
      initialData: false,
      builder: (context, isLoadingSnapshot) {
        final isLoading = isLoadingSnapshot.data ?? false;
        return ListenableBuilder(
          listenable: Listenable.merge([
            controller.trackListenable,
            controller.lyricsListenable,
          ]),
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: AnimatedPadding(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(
                    horizontal: _immersiveLyrics ? 8 : 0,
                    vertical: _immersiveLyrics ? 6 : 0,
                  ),
                  child: LyricsView(
                    lyrics: controller.currentLyrics,
                    positionListenable: _lyricsPosition,
                    isLoading: isLoading,
                    offset: controller.lyricOffset,
                    onNudgeOffset: controller.nudgeLyricOffset,
                    onResetOffset: controller.resetLyricOffset,
                    onSeekToLine: controller.seek,
                    onFetchOnline: controller.refreshLyrics,
                    onSearchOnline: (title, artist) async {
                      await controller.searchLyricsOnline(
                        title,
                        artist: artist,
                      );
                    },
                    initialTitle: controller.currentTrack?.title,
                    initialArtist: controller.currentTrack?.artist,
                    logger: controller.logger,
                    displayMode: controller.lyricsDisplayMode,
                    textSize: _lyricsTextSize,
                    onDisplayModeChanged: controller.setLyricsDisplayMode,
                    onTextSizeChanged: (size) =>
                        setState(() => _lyricsTextSize = size),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, footerBox) {
                  final controls = <Widget>[
                    if (!_immersiveLyrics)
                      FButton(
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        prefix: const Icon(FLucideIcons.refreshCw, size: 13),
                        onPress: controller.refreshLyrics,
                        child: const Text(
                          'Refresh lyrics',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    FButton(
                      key: const Key('lyrics_provider_picker_btn'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: FButtonVariant.outline,
                      prefix: const Icon(FLucideIcons.sliders, size: 13),
                      onPress: () => LyricsProviderPicker.show(
                        context: context,
                        controller: controller,
                      ),
                      child: const Text(
                        'Providers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    FButton(
                      key: const Key('immersive_lyrics_toggle'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: _immersiveLyrics
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      prefix: Icon(
                        _immersiveLyrics
                            ? FLucideIcons.minimize2
                            : FLucideIcons.maximize2,
                        size: 13,
                      ),
                      onPress: () =>
                          setState(() => _immersiveLyrics = !_immersiveLyrics),
                      child: Text(_immersiveLyrics ? 'Exit Focus' : 'Focus'),
                    ),
                  ];
                  if (footerBox.maxWidth < 340) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < controls.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            controls[i],
                          ],
                        ],
                      ),
                    );
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: controls,
                  );
                },
              ),
            ],
          ),
        );
      },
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
      if (dsp.crossfade > Duration.zero)
        'Crossfade ${dsp.crossfade.inSeconds}s',
    ];
    final signalStages = <({String stage, String detail})>[
      (stage: 'SOURCE', detail: dapBadge ?? track.sourceId.toUpperCase()),
      const (stage: 'DECODE', detail: 'mpv • native pipeline'),
      if (dspStages.isNotEmpty) (stage: 'DSP', detail: dspStages.join(' → ')),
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
      if (track.bitrate != null)
        _row(context, 'Bitrate', '${track.bitrate} kbps'),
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
    Track track, {
    required bool showUtilityPills,
  }) {
    final colors = context.theme.colors;
    final rawAccent = controller.activeAccentColor(colors.primary);
    final accent = NowPlayingPalette.resolveTint(rawAccent);
    final onAccent = NowPlayingPalette.onAccentColor(accent);
    final effectiveDuration = track.duration > Duration.zero
        ? track.duration
        : playback.duration;
    final totalMs = effectiveDuration.inMilliseconds;
    final peaks =
        (track.waveformPeaks != null && track.waveformPeaks!.isNotEmpty)
        ? track.waveformPeaks!
        : _fallbackPeaks(track.id);
    final shuffleActive = controller.shuffleEnabled;
    final repeatMode = controller.repeatMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final shortHeight = MediaQuery.sizeOf(context).height < 480;
        final waveHeight = (w * 0.105).clamp(
          shortHeight ? 26.0 : 30.0,
          shortHeight ? 34.0 : 48.0,
        );
        final playSize = shortHeight
            ? (w * 0.14).clamp(52.0, 58.0)
            : (w * 0.18).clamp(54.0, 72.0);
        final skipSize = (playSize * 0.72).clamp(40.0, 52.0);
        final auxSize = (playSize * 0.68).clamp(42.0, 48.0);
        final playIconSize = (playSize * 0.42).clamp(22.0, 30.0);
        final skipIconSize = (skipSize * 0.50).clamp(18.0, 26.0);
        final auxIconSize = (auxSize * 0.45).clamp(16.0, 22.0);

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 6,
            vertical: shortHeight ? 0 : 4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<Duration>(
                valueListenable: _smoothedProgress.clockListenable,
                builder: (context, position, _) {
                  final crossfade = controller.dspProfile.crossfade;
                  final toEnd = track.duration - position;
                  final showPill =
                      crossfade > Duration.zero &&
                      playback.isPlaying &&
                      toEnd > Duration.zero &&
                      toEnd <= crossfade &&
                      controller.queue.currentIndex >= 0 &&
                      controller.queue.currentIndex + 1 <
                          controller.queue.tracks.length;
                  if (!showPill) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FBadge(
                      key: const Key('crossfade_peek_pill'),
                      variant: FBadgeVariant.secondary,
                      child: Text(
                        'Fading into: ${controller.queue.tracks[controller.queue.currentIndex + 1].title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                },
              ),
              if (track.sourceId != 'local' &&
                  (track.waveformPeaks == null || track.waveformPeaks!.isEmpty))
                SquigglySeekbar(
                  key: const Key('now_playing_squiggly_seekbar'),
                  progressListenable: _smoothedProgress.fractionListenable,
                  duration: effectiveDuration,
                  color: accent,
                  isPlaying: playback.isPlaying,
                  isBuffering: playback.status == PlaybackStatus.loading,
                  seekPreview: _seekPreview,
                  onSeek: (track.isLiveStream || totalMs <= 0)
                      ? null
                      : (target) {
                          controller.logger.info(
                            'Now Playing: seek to ${_formatDuration(target)}',
                          );
                          controller.seek(target);
                        },
                )
              else
                WaveformSeekbar(
                  peaks: peaks,
                  progress: _smoothedProgress.fractionListenable.value,
                  progressListenable: _smoothedProgress.fractionListenable,
                  duration: effectiveDuration,
                  isPlaying: playback.isPlaying,
                  isBuffering: playback.status == PlaybackStatus.loading,
                  isLiveStream: track.isLiveStream,
                  abLoopStart: controller.abLoopStart,
                  abLoopEnd: controller.abLoopEnd,
                  bookmarks: controller.currentTrackBookmarks,
                  height: waveHeight,
                  color: colors.foreground.withValues(alpha: 0.25),
                  playedColor: accent,
                  onSeek: (track.isLiveStream || totalMs <= 0)
                      ? null
                      : (fraction) {
                          final target = Duration(
                            milliseconds: (totalMs * fraction).round(),
                          );
                          controller.logger.info(
                            'Now Playing: seek to ${_formatDuration(target)}',
                          );
                          controller.seek(target);
                        },
                  onScrubStart: (position) {
                    controller.logger.info('Now Playing: scrub start');
                    _seekPreview.begin(position);
                  },
                  onScrubUpdate: _seekPreview.update,
                  onScrubEnd: _seekPreview.hold,
                  onScrubCancel: (_) => _seekPreview.cancel(),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([
                      _smoothedProgress.clockListenable,
                      _seekPreview,
                    ]),
                    builder: (context, _) {
                      final shown =
                          _seekPreview.value ??
                          _smoothedProgress.clockListenable.value;
                      return Text(
                        _formatDuration(shown),
                        style: TextStyle(
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.mutedForeground,
                        ),
                      );
                    },
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: GestureDetector(
                        key: const Key('timestamp_speed_chip'),
                        onTap: () {
                          const speeds = [1.0, 1.25, 1.5, 2.0, 0.75];
                          final next =
                              speeds[(speeds.indexOf(
                                        controller.dspProfile.playbackSpeed,
                                      ) +
                                      1) %
                                  speeds.length];
                          controller.setPlaybackSpeed(next);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.foreground.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${controller.dspProfile.playbackSpeed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: colors.foreground.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('duration_toggle'),
                    onTap: track.isLiveStream
                        ? null
                        : () =>
                              setState(() => _showRemaining = !_showRemaining),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _smoothedProgress.clockListenable,
                        _seekPreview,
                      ]),
                      builder: (context, _) {
                        final shown =
                            _seekPreview.value ??
                            _smoothedProgress.clockListenable.value;
                        final remaining = (effectiveDuration - shown).isNegative
                            ? Duration.zero
                            : effectiveDuration - shown;
                        return Text(
                          track.isLiveStream
                              ? 'LIVE STREAM'
                              : (_showRemaining
                                    ? '−${_formatDuration(remaining)}'
                                    : _formatDuration(effectiveDuration)),
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.mutedForeground,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              SizedBox(height: shortHeight ? 6 : 12),
              LayoutBuilder(
                builder: (context, rowBox) {
                  final transportRow = Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          _TransportIconButton(
                            key: const Key('shuffle_button'),
                            size: auxSize,
                            semanticLabel: shuffleActive
                                ? 'Shuffle on'
                                : 'Shuffle off',
                            tint: accent,
                            onTap: () {
                              controller.logger.info(
                                'Now Playing: shuffle ${controller.shuffleEnabled ? 'off' : 'on'}',
                              );
                              controller.toggleShuffle();
                            },
                            icon: Icon(
                              FLucideIcons.shuffle,
                              size: auxIconSize,
                              color: shuffleActive
                                  ? accent
                                  : colors.mutedForeground,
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
                        key: const Key('prev_track_button'),
                        size: skipSize,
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
                          unawaited(HapticEvent.confirm());
                          final target =
                              playback.position - const Duration(seconds: 15);
                          controller.seek(
                            target.isNegative ? Duration.zero : target,
                          );
                        },
                        icon: Icon(
                          FLucideIcons.skipBack,
                          size: skipIconSize,
                          color: colors.foreground,
                        ),
                      ),
                      GestureDetector(
                        onTapDown: (_) => setState(() => _playPressed = true),
                        onTapUp: (_) => setState(() => _playPressed = false),
                        onTapCancel: () => setState(() => _playPressed = false),
                        onTap: () {
                          unawaited(HapticEvent.press());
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
                              key: const Key('play_pause_morph_container'),
                              duration: const Duration(milliseconds: 90),
                              curve: Curves.easeOutCubic,
                              width: playSize,
                              height: playSize,
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(
                                  playback.isPlaying
                                      ? playSize / 2
                                      : playSize * 0.28,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: playback.isPlaying
                                    ? Icon(
                                        FLucideIcons.pause,
                                        key: const ValueKey(true),
                                        size: playIconSize,
                                        color: onAccent,
                                      )
                                    : SolidPlayIcon(
                                        key: const ValueKey(false),
                                        size: playIconSize,
                                        color: onAccent,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _TransportIconButton(
                        key: const Key('next_track_button'),
                        size: skipSize,
                        semanticLabel: 'Next track',
                        tint: accent,
                        onTap: controller.next,
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          final target =
                              playback.position + const Duration(seconds: 30);
                          controller.seek(
                            target > track.duration ? track.duration : target,
                          );
                        },
                        icon: Icon(
                          FLucideIcons.skipForward,
                          size: skipIconSize,
                          color: colors.foreground,
                        ),
                      ),
                      _TransportIconButton(
                        key: const Key('repeat_button'),
                        size: auxSize,
                        semanticLabel: 'Repeat ${repeatMode.name}',
                        tint: accent,
                        onTap: () {
                          final nextMode = controller.cycleRepeatMode();
                          controller.logger.info(
                            'Now Playing: repeat ${nextMode.name}',
                          );
                        },
                        icon: Icon(
                          repeatMode == RepeatMode.one
                              ? FLucideIcons.repeat1
                              : FLucideIcons.repeat,
                          size: auxIconSize,
                          color: repeatMode == RepeatMode.off
                              ? colors.mutedForeground
                              : accent,
                        ),
                      ),
                    ],
                  );
                  if (rowBox.maxWidth < 290) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 290, child: transportRow),
                    );
                  }
                  return transportRow;
                },
              ),
              if (showUtilityPills) ...[
                const SizedBox(height: 10),
                _utilityPills(context),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _utilityPills(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        FButton(
          size: FButtonSizeVariant.xs,
          mainAxisSize: MainAxisSize.min,
          variant: FButtonVariant.outline,
          onPress: () {
            const speeds = [1.0, 1.25, 1.5, 2.0, 0.75];
            final next =
                speeds[(speeds.indexOf(controller.dspProfile.playbackSpeed) +
                        1) %
                    speeds.length];
            controller.setPlaybackSpeed(next);
          },
          child: Text(
            '${controller.dspProfile.playbackSpeed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x Speed',
          ),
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
        FButton(
          key: const Key('ab_loop_pill'),
          size: FButtonSizeVariant.xs,
          mainAxisSize: MainAxisSize.min,
          variant: controller.abLoopStart != null
              ? FButtonVariant.primary
              : FButtonVariant.outline,
          onPress: controller.toggleAbLoopMarker,
          child: Text(
            controller.abLoopStart == null
                ? 'A–B Loop'
                : (controller.abLoopEnd == null ? 'Set B' : 'Clear A–B'),
          ),
        ),
        FButton(
          key: const Key('add_bookmark_pill'),
          size: FButtonSizeVariant.xs,
          mainAxisSize: MainAxisSize.min,
          variant: controller.currentTrackBookmarks.isNotEmpty
              ? FButtonVariant.primary
              : FButtonVariant.outline,
          onPress: () {
            HapticFeedback.selectionClick();
            controller.addBookmark();
          },
          child: Text(
            controller.currentTrackBookmarks.isEmpty
                ? 'Pin Bookmark'
                : 'Pin (${controller.currentTrackBookmarks.length})',
          ),
        ),
        if (controller.currentTrackBookmarks.isNotEmpty)
          FButton(
            key: const Key('clear_bookmarks_pill'),
            size: FButtonSizeVariant.xs,
            mainAxisSize: MainAxisSize.min,
            variant: FButtonVariant.ghost,
            onPress: controller.clearBookmarks,
            child: const Text('Clear Pins'),
          ),
      ],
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

class _BackdropHost extends StatefulWidget {
  const _BackdropHost({
    required this.controller,
    required this.fallbackPrimary,
    this.onBuildForTest,
  });

  final PlayerController controller;
  final Color fallbackPrimary;
  final VoidCallback? onBuildForTest;

  @override
  State<_BackdropHost> createState() => _BackdropHostState();
}

class _BackdropHostState extends State<_BackdropHost> {
  late String _cacheKey;
  late Color _seedColor;
  late int _trackNumber;

  @override
  void initState() {
    super.initState();
    _syncFields();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant _BackdropHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _syncFields();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _syncFields() {
    final current = widget.controller.currentTrack;
    _cacheKey = current == null
        ? ''
        : (widget.controller.resolvedThumbnailUri(current)?.toString() ??
              widget.controller.resolvedArtworkUri(current)?.toString() ??
              current.id);
    _seedColor = widget.controller.activeAccentColor(widget.fallbackPrimary);
    _trackNumber =
        current?.trackNumber ?? (widget.controller.queue.currentIndex + 1);
  }

  void _onControllerChanged() {
    final current = widget.controller.currentTrack;
    final nextKey = current == null
        ? ''
        : (widget.controller.resolvedThumbnailUri(current)?.toString() ??
              widget.controller.resolvedArtworkUri(current)?.toString() ??
              current.id);
    final nextSeed = widget.controller.activeAccentColor(
      widget.fallbackPrimary,
    );
    final nextNum =
        current?.trackNumber ?? (widget.controller.queue.currentIndex + 1);
    if (nextKey != _cacheKey ||
        nextSeed != _seedColor ||
        nextNum != _trackNumber) {
      setState(() {
        _cacheKey = nextKey;
        _seedColor = nextSeed;
        _trackNumber = nextNum;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        EditorialColorBackdrop(
          seedColor: _seedColor,
          cacheKey: _cacheKey,
          trackNumber: _trackNumber,
          onBuildForTest: widget.onBuildForTest,
        ),
        Positioned.fill(
          child: LyricsContrastScrim(
            backgroundColors: [
              Color.lerp(const Color(0xFF0A0B0E), _seedColor, 0.28)!,
            ],
            foregroundColor: context.theme.colors.foreground,
          ),
        ),
      ],
    );
  }
}

class _ClickableArtistsLine extends StatelessWidget {
  const _ClickableArtistsLine({
    required this.rawArtist,
    required this.note,
    required this.compact,
    required this.onTapArtist,
  });

  final String rawArtist;
  final String? note;
  final bool compact;
  final ValueChanged<String> onTapArtist;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final artists = MultiArtistParser.parse(rawArtist);
    final displayArtists = artists.isEmpty ? [rawArtist] : artists;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < displayArtists.length; i++) ...[
            if (i > 0)
              Text(
                ', ',
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  color: colors.mutedForeground,
                ),
              ),
            GestureDetector(
              key: i == 0
                  ? const Key('now_playing_artist_tap')
                  : Key('now_playing_artist_link_${displayArtists[i]}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onTapArtist(displayArtists[i]),
              child: Text(
                displayArtists[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  color: colors.mutedForeground,
                  decoration: TextDecoration.underline,
                  decorationColor: colors.mutedForeground.withValues(
                    alpha: 0.4,
                  ),
                ),
              ),
            ),
          ],
          if (note != null && note!.isNotEmpty)
            Text(
              ' · "$note"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                color: colors.mutedForeground,
              ),
            ),
        ],
      ),
    );
  }
}

class _InlineVolumeControl extends StatelessWidget {
  const _InlineVolumeControl({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller.settingsListenable,
      builder: (context, _) {
        final vol = (controller.volume / 100.0).clamp(0.0, 1.0);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FButton.icon(
              key: const Key('now_playing_mute_btn'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: controller.toggleMute,
              child: Icon(
                vol <= 0.001 ? FLucideIcons.volumeX : FLucideIcons.volume2,
                size: 15,
                color: colors.mutedForeground,
              ),
            ),
            GestureDetector(
              key: const Key('now_playing_volume_slider'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => controller.setVolume(
                (d.localPosition.dx / 84.0).clamp(0.0, 1.0) * 100.0,
              ),
              onHorizontalDragUpdate: (d) => controller.setVolume(
                (d.localPosition.dx / 84.0).clamp(0.0, 1.0) * 100.0,
              ),
              child: SizedBox(
                width: 84,
                height: 24,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 4,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(color: colors.border),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: vol,
                            child: ColoredBox(color: colors.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
