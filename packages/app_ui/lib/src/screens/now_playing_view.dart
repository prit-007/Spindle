import 'dart:async';
import 'dart:math' as math;

import 'package:app_ui/src/haptics.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/playback_seek_preview.dart';
import 'package:app_ui/src/smoothed_progress.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:app_ui/src/widgets/back_inlay_card.dart';
import 'package:app_ui/src/widgets/cd_spine_queue_panel.dart';
import 'package:app_ui/src/widgets/device_connect_sheet.dart';
import 'package:app_ui/src/widgets/editorial_color_backdrop.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/eq_profile_dialog.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/jewel_case_disc_stage.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/lyrics_provider_picker.dart';
import 'package:app_ui/src/widgets/immersive_marquee.dart';
import 'package:app_ui/src/widgets/radio_broadcast_stage.dart';
import 'package:app_ui/src/widgets/signal_path_panel.dart';
import 'package:app_ui/src/widgets/solid_play_icon.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';
import 'package:app_ui/src/window_size_class.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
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
    this.liteMode = false,
    this.openQueueOnInit = false,
    this.onBackdropBuildForTest,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onClose;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;
  final bool liteMode;
  final bool openQueueOnInit;
  final VoidCallback? onBackdropBuildForTest;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView>
    with TickerProviderStateMixin {
  bool _showRemaining = false;
  bool _playPressed = false;
  Offset? _doubleTapPos;
  final int _edgeSeekMultiplier = 1;
  Timer? _edgeSeekTimer;

  /// Drag-to-dismiss offset. Using a [ValueNotifier] means drag frames
  /// repaint only the Transform/ClipRRect subtree — the entire screen tree
  /// is NOT rebuilt every frame during the drag gesture.
  final ValueNotifier<double> _dragOffsetY = ValueNotifier<double>(0);
  String? _lastTrackId;
  int _lastQueueIndex = -1;
  bool _programmaticPageJump = false;
  Track? _dislikedPromptTrack;
  late final PageController _artPageController;
  ({Track track, int index})? _pendingRemoved;
  Timer? _undoTimer;
  PlaylistCopilotResult? _copilotResult;
  bool _loadingCopilot = false;
  bool _immersiveLyrics = false;
  bool _mobileLyricsOpen = false;
  bool _showLyrics = false;
  bool _showQueue = false;
  bool _showInfo = false;
  int _compactLandscapeTab = 0;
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
    controller.addListener(_syncTrackPage);
    controller.playbackListenable.addListener(_syncProgress);
    _syncTrackPage();
    _syncProgress();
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

  /// Coalesces high-frequency playhead updates into ~12 fps lyric rebuilds.
  void _pushLyricsPosition() {
    final next = _smoothedProgress.value;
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
        if ((_smoothedProgress.value - _lyricsPosition.value).abs() >=
            const Duration(milliseconds: 80)) {
          _lyricsPosition.value = _smoothedProgress.value;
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
      _programmaticPageJump = true;
      final disableAnims =
          mounted && MediaQuery.maybeDisableAnimationsOf(context) == true;
      if (disableAnims || liteMode) {
        _artPageController.jumpToPage(newIdx);
        _programmaticPageJump = false;
      } else {
        unawaited(
          _artPageController
              .animateToPage(
                newIdx,
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
              )
              .whenComplete(() => _programmaticPageJump = false),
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
            isLandscape);
    final artSize = wide
        ? math
              .min(math.min(width * 0.32, size.height * 0.46), 400.0)
              .clamp(112.0, 400.0)
        : math.min(width * 0.78, 330.0);
    // dragFraction/dragScale/dragRadius are computed inside the
    // ValueListenableBuilder below so drag frames repaint only the
    // transform subtree, not the entire widget tree.

    final Widget body = isCompactLandscape
        ? _compactLandscapeDualDeck(context, track)
        : wide
        ? shortLandscape
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 44,
                        child: Column(
                          children: [
                            Expanded(
                              child: Center(
                                child: SingleChildScrollView(
                                  child: ListenableBuilder(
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
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ListenableBuilder(
                              listenable: controller,
                              builder: (context, _) {
                                final current =
                                    controller.currentTrack ?? track;
                                return _transport(
                                  context,
                                  controller.playback,
                                  current,
                                  showUtilityPills: false,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(flex: 56, child: _lyricsAndQueueTabs(context)),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          width >= 1024 ? 24 : 32,
                          8,
                          width >= 1024 ? 24 : 32,
                          16,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (width >= 1024) ...[
                              Expanded(
                                flex: 28,
                                child: DecoratedBox(
                                  key: const Key(
                                    'desktop_now_playing_queue_panel',
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF13151A)
                                        .withValues(alpha: 0.86),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: context.theme.colors.border,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      14,
                                      12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              FLucideIcons.listMusic,
                                              size: 15,
                                              color:
                                                  context.theme.colors.primary,
                                            ),
                                            const SizedBox(width: 8),
                                            const Expanded(
                                              child: Text(
                                                'Queue',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Expanded(
                                          child: _showQueue
                                              ? CdSpineQueuePanel(
                                                  controller: controller,
                                                  accentColor:
                                                      NowPlayingPalette.resolveTint(
                                                        controller
                                                            .activeAccentColor(
                                                              context
                                                                  .theme
                                                                  .colors
                                                                  .primary,
                                                            ),
                                                      ),
                                                )
                                              : Builder(
                                                  builder: (context) {
                                                    final list =
                                                        ListenableBuilder(
                                                          listenable:
                                                              controller,
                                                          builder:
                                                              (context, _) =>
                                                                  _queueList(
                                                                    context,
                                                                  ),
                                                        );
                                                    if (Localizations.maybeLocaleOf(
                                                          context,
                                                        ) !=
                                                        null) {
                                                      return list;
                                                    }
                                                    return Localizations(
                                                      locale: const Locale(
                                                        'en',
                                                      ),
                                                      delegates: const [
                                                        DefaultWidgetsLocalizations
                                                            .delegate,
                                                      ],
                                                      child: list,
                                                    );
                                                  },
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 20),
                            ],
                            Expanded(
                              flex: width >= 1024 ? 38 : 48,
                              child: LayoutBuilder(
                                builder: (context, heroConstraints) {
                                  final stageArt = math
                                      .min(
                                        math.min(
                                          heroConstraints.maxWidth * 0.72,
                                          heroConstraints.maxHeight - 148.0,
                                        ),
                                        400.0,
                                      )
                                      .clamp(140.0, 400.0);
                                  return Center(
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ListenableBuilder(
                                            listenable: controller,
                                            builder: (context, _) {
                                              final current =
                                                  controller.currentTrack ??
                                                  track;
                                              return _trackHero(
                                                context,
                                                current,
                                                artSize: stageArt,
                                              );
                                            },
                                          ),
                                          const SizedBox(height: 10),
                                          _panelToggleBar(
                                            context,
                                            isDesktopDual: width >= 1280,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            SizedBox(width: width >= 1024 ? 20 : 32),
                            Expanded(
                              flex: width >= 1024 ? 34 : 52,
                              child: DecoratedBox(
                                key: const Key(
                                  'desktop_now_playing_side_panel',
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF13151A),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: context.theme.colors.border,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    10,
                                    16,
                                    12,
                                  ),
                                  child: width >= 1024
                                      ? _lyricsAndInfoTabs(context)
                                      : _lyricsAndQueueTabs(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DecoratedBox(
                      key: const Key('desktop_now_playing_transport_bar'),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0B0E).withValues(alpha: 0.78),
                        border: Border(
                          top: BorderSide(color: context.theme.colors.border),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(32, 10, 32, 14),
                        child: ListenableBuilder(
                          listenable: controller,
                          builder: (context, _) {
                            final current = controller.currentTrack ?? track;
                            return _transport(
                              context,
                              controller.playback,
                              current,
                              showUtilityPills: true,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: (_showLyrics || _mobileLyricsOpen) && !_showInfo
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _compactTrayHeader(context, track),
                            Expanded(child: _lyricsPanel(context)),
                          ],
                        )
                      : _showQueue && !_showInfo
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _compactTrayHeader(context, track),
                            Expanded(
                              child: CdSpineQueuePanel(
                                controller: controller,
                                accentColor: NowPlayingPalette.resolveTint(
                                  controller.activeAccentColor(
                                    context.theme.colors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : LayoutBuilder(
                          builder: (context, stageConstraints) {
                            final stageArt = math
                                .min(
                                  stageConstraints.maxWidth * 0.78,
                                  math.max(
                                    120.0,
                                    stageConstraints.maxHeight - 86.0,
                                  ),
                                )
                                .clamp(120.0, 310.0);
                            return Center(
                              child: SingleChildScrollView(
                                child: ListenableBuilder(
                                  listenable: controller,
                                  builder: (context, _) {
                                    final current =
                                        controller.currentTrack ?? track;
                                    return _trackHero(
                                      context,
                                      current,
                                      artSize: stageArt,
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 4),
                ListenableBuilder(
                  listenable: controller,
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
                const SizedBox(height: 4),
                _panelToggleBar(context, isDesktopDual: false),
              ],
            ),
          );

    final colors = context.theme.colors;

    final Widget surface = Stack(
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
              if (!isCompactLandscape) _topBar(context, track),
              Expanded(child: body),
            ],
          ),
        ),
      ],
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
        if (isShift && event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          final target =
              controller.playback.position - const Duration(seconds: 5);
          unawaited(
            controller.seek(target.isNegative ? Duration.zero : target),
          );
          return KeyEventResult.handled;
        }
        if (isShift && event.logicalKey == LogicalKeyboardKey.arrowRight) {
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

  Widget _compactLandscapeDualDeck(BuildContext context, Track track) {
    final colors = context.theme.colors;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final canvasColor =
        Color.lerp(colors.background, tint, 0.09) ?? colors.background;

    return Padding(
      key: const Key('now_playing_compact_landscape_deck'),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left Turntable Deck (44%)
          Expanded(
            flex: 44,
            child: Column(
              children: [
                SizedBox(
                  height: 36,
                  child: Row(
                    children: [
                      if (onClose != null)
                        FButton.icon(
                          key: const Key('now_playing_close_button'),
                          variant: FButtonVariant.ghost,
                          size: FButtonSizeVariant.xs,
                          onPress: onClose,
                          child: const Icon(FLucideIcons.chevronDown, size: 18),
                        ),
                      const Spacer(),
                      Flexible(
                        child: FBadge(
                          variant: FBadgeVariant.secondary,
                          child: Text(
                            'PLAYING FROM ${track.sourceId.toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final discSize = math
                          .min((box.maxWidth - 28) / 1.12, box.maxHeight - 12)
                          .clamp(100.0, 290.0);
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
                const SizedBox(height: 4),
                _panelToggleBar(context, isDesktopDual: false),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(width: 1, color: colors.border),
          const SizedBox(width: 12),
          // Right Interactive Deck (56%)
          Expanded(
            flex: 56,
            child: Column(
              key: const Key('now_playing_compact_right_deck'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top utility & 3-option segmented switcher
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (_dapBadgeText(track) case final badgeText?)
                      FBadge(
                        key: const Key('xray_signal_badge'),
                        variant: FBadgeVariant.secondary,
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    FButton.icon(
                      key: const Key('compact_landscape_favorite'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => controller.toggleFavorite(track),
                      child: Icon(
                        FLucideIcons.heart,
                        size: 15,
                        color: controller.isFavorite(track.id)
                            ? tint
                            : colors.mutedForeground,
                      ),
                    ),
                    FButton.icon(
                      key: const Key('compact_landscape_dislike'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => _handleDislike(track),
                      child: Icon(
                        FLucideIcons.thumbsDown,
                        size: 15,
                        color: controller.isDisliked(track.id)
                            ? colors.destructive
                            : colors.mutedForeground,
                      ),
                    ),
                    for (final (idx, label) in [
                      (0, 'Controls'),
                      (1, 'Karaoke'),
                      (2, 'Up Next'),
                    ])
                      FButton(
                        key: Key('landscape_mode_$idx'),
                        variant: _compactLandscapeTab == idx
                            ? FButtonVariant.primary
                            : FButtonVariant.outline,
                        size: FButtonSizeVariant.xs,
                        onPress: () =>
                            setState(() => _compactLandscapeTab = idx),
                        child: Text(label),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: switch (_compactLandscapeTab) {
                    1 => ListenableBuilder(
                      listenable: Listenable.merge([
                        _lyricsPosition,
                        _seekPreview,
                      ]),
                      builder: (context, _) => LyricsView(
                        lyrics: controller.currentLyrics,
                        position: _seekPreview.value ?? _lyricsPosition.value,
                        offset: controller.lyricOffset,
                        onNudgeOffset: controller.nudgeLyricOffset,
                        onResetOffset: controller.resetLyricOffset,
                        onSeekToLine: controller.seek,
                        displayMode: controller.lyricsDisplayMode,
                        onDisplayModeChanged: controller.setLyricsDisplayMode,
                        textSize: 0.9,
                        isSmallScreen: true,
                      ),
                    ),
                    2 => UpNextQueueBody(
                      controller: controller,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    _ => SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ImmersiveMarquee(
                            text: MetadataCleaner.clean(track.title),
                            fadeColor: canvasColor,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          ImmersiveMarquee(
                            text: MetadataCleaner.clean(track.artist),
                            fadeColor: canvasColor,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.mutedForeground,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ListenableBuilder(
                            listenable: controller,
                            builder: (context, _) => _transport(
                              context,
                              controller.playback,
                              controller.currentTrack ?? track,
                              showUtilityPills: false,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FButton(
                                key: const Key('open_tools_sheet'),
                                variant: FButtonVariant.outline,
                                size: FButtonSizeVariant.xs,
                                prefix: const Icon(
                                  FLucideIcons.slidersHorizontal,
                                  size: 13,
                                ),
                                onPress: () =>
                                    _openAudioAndDetailsSheet(context, track),
                                child: const Text('EQ & Audio'),
                              ),
                              FButton(
                                variant: FButtonVariant.outline,
                                size: FButtonSizeVariant.xs,
                                prefix: const Icon(
                                  FLucideIcons.activity,
                                  size: 13,
                                ),
                                onPress: () => _openXRaySheet(context, track),
                                child: const Text('X-Ray Signal Path'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  },
                ),
              ],
            ),
          ),
        ],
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
              SizedBox(
                width: 40,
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

  Widget _trackHero(
    BuildContext context,
    Track track, {
    required double artSize,
  }) {
    final colors = context.theme.colors;
    final isPlaying = controller.isPlaying;
    final tint = NowPlayingPalette.resolveTint(
      controller.activeAccentColor(colors.primary),
    );
    final canvasColor =
        Color.lerp(colors.background, tint, 0.09) ?? colors.background;
    final queueTracks = controller.queue.tracks.isEmpty
        ? <Track>[track]
        : controller.queue.tracks;
    final activeIdx = controller.queue.currentIndex.clamp(
      0,
      queueTracks.length - 1,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: artSize,
          child: PageView.builder(
            key: const Key('artwork_page_view'),
            controller: _artPageController,
            physics: const BouncingScrollPhysics(),
            itemCount: queueTracks.length,
            onPageChanged: (newIndex) {
              if (_programmaticPageJump) return;
              if (newIndex != controller.queue.currentIndex) {
                controller.playAt(newIndex);
              }
            },
            itemBuilder: (context, index) {
              final pageTrack = queueTracks[index];
              final isCurrentPage = index == activeIdx;
              return AnimatedBuilder(
                animation: _artPageController,
                builder: (context, child) {
                  var delta = 0.0;
                  if (_artPageController.positions.length == 1 &&
                      _artPageController.position.haveDimensions) {
                    final page =
                        _artPageController.page ?? activeIdx.toDouble();
                    delta = (page - index).abs().clamp(0.0, 1.0);
                  } else {
                    delta = isCurrentPage ? 0.0 : 1.0;
                  }
                  final pageScale = 1.0 - (delta * 0.12);
                  // Use scale only: an [Opacity] layer here forces Impeller to
                  // inherit opacity into the artwork/shimmer contents, which
                  // logs `SetInheritedOpacity ... CanAcceptOpacity returns
                  // false` and adds a full-page saveLayer per drag frame.
                  return Transform.scale(scale: pageScale, child: child);
                },
                child: Center(
                  child: GestureDetector(
                    onDoubleTapDown: isCurrentPage
                        ? (details) => _doubleTapPos = details.localPosition
                        : null,
                    onDoubleTap: isCurrentPage
                        ? () {
                            final pos = _doubleTapPos;
                            if (pos == null || track.isLiveStream) return;
                            final playbackPos = controller.playback.position;
                            if (pos.dx < artSize / 3) {
                              final step = 15 * _edgeSeekMultiplier;
                              final target =
                                  playbackPos - Duration(seconds: step);
                              unawaited(HapticEvent.confirm());
                              controller.seek(
                                target.isNegative ? Duration.zero : target,
                              );
                            } else if (pos.dx > (artSize * 2) / 3) {
                              final step = 30 * _edgeSeekMultiplier;
                              final target =
                                  playbackPos + Duration(seconds: step);
                              unawaited(HapticEvent.confirm());
                              controller.seek(
                                target > track.duration
                                    ? track.duration
                                    : target,
                              );
                            }
                          }
                        : null,
                    child: !isCurrentPage
                        ? ClipOval(
                            child: SizedBox(
                              width: artSize,
                              height: artSize,
                              child: _artwork(
                                context,
                                pageTrack,
                                size: artSize,
                              ),
                            ),
                          )
                        : track.isLiveStream
                        ? RadioBroadcastStage(
                            stationId: track.id,
                            stationTitle: track.title,
                            size: artSize,
                            isPlaying: isPlaying,
                            accentColor: tint,
                            artworkUri: controller.resolvedArtworkUri(track),
                            thumbnailUri: controller.resolvedThumbnailUri(
                              track,
                            ),
                            bitrateKbps: track.bitrate,
                            format: track.format,
                          )
                        : _jewelCaseStage(
                            context,
                            track,
                            size: (artSize / 1.12).clamp(110.0, 340.0),
                          ),
                  ),
                ),
              );
            },
          ),
        ),
        _inlineActiveLyricPreview(context, accent: tint),
        const SizedBox(height: 16),
        Column(
          key: const Key('now_playing_track_header'),
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ImmersiveMarquee(
              text: MetadataCleaner.clean(track.title),
              fadeColor: canvasColor,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              key: const Key('now_playing_artist_tap'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final primaryArtist =
                    MultiArtistParser.parse(MetadataCleaner.clean(track.artist))
                        .firstOrNull ??
                    MetadataCleaner.clean(track.artist);
                final lower = primaryArtist.toLowerCase();
                final artistTracks = controller.libraryTracks
                    .where((t) {
                      final parsed = MultiArtistParser.parse(
                        MetadataCleaner.clean(t.artist),
                      );
                      return parsed.any((a) => a.toLowerCase() == lower);
                    })
                    .toList(growable: false);
                Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => ArtistView(
                      artistName: primaryArtist,
                      tracks: artistTracks.isEmpty ? [track] : artistTracks,
                      controller: controller,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    transitionsBuilder: (_, animation, _, child) =>
                        FadeTransition(opacity: animation, child: child),
                  ),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: ImmersiveMarquee(
                      text: MetadataCleaner.clean(track.artist),
                      fadeColor: canvasColor,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: colors.foreground.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    FLucideIcons.chevronRight,
                    size: 14,
                    color: colors.foreground.withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (track.isLiveStream)
                  FBadge(
                    key: const Key('live_stream_badge'),
                    variant: FBadgeVariant.primary,
                    child: const Text('LIVE'),
                  )
                else if (_dapBadgeText(track) case final badgeText?)
                  GestureDetector(
                    key: const Key('xray_signal_badge'),
                    onTap: () => _openXRaySheet(context, track),
                    child: FBadge(
                      variant: FBadgeVariant.secondary,
                      child: Text(
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                FButton.icon(
                  key: const Key('now_playing_like_btn'),
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.xs,
                  onPress: () => controller.toggleFavorite(track),
                  child: Icon(
                    FLucideIcons.thumbsUp,
                    size: 15,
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
                    size: 15,
                    color: controller.isDisliked(track.id)
                        ? colors.destructive
                        : colors.mutedForeground,
                  ),
                ),
                if (track.sourceId != 'local' && !track.isLiveStream)
                  Builder(
                    builder: (context) {
                      final dlProg = controller.downloadProgressFor(track.id);
                      final isDl = controller.isTrackDownloaded(track.id);
                      if (dlProg != null) {
                        return FBadge(
                          key: const Key('np_download_track_btn'),
                          variant: FBadgeVariant.secondary,
                          child: Text('${(dlProg * 100).round()}%'),
                        );
                      }
                      return FButton.icon(
                        key: const Key('np_download_track_btn'),
                        variant: FButtonVariant.ghost,
                        size: FButtonSizeVariant.xs,
                        onPress: isDl
                            ? null
                            : () => unawaited(controller.downloadTrack(track)),
                        child: Icon(
                          isDl
                              ? FLucideIcons.circleCheck
                              : FLucideIcons.download,
                          size: 15,
                          color: isDl ? colors.primary : colors.mutedForeground,
                        ),
                      );
                    },
                  ),
              ],
            ),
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
        ),
      ],
    );
  }

  void _toggleLyricsMode({required bool isDesktopDual}) {
    setState(() {
      _showLyrics = !_showLyrics;
      _mobileLyricsOpen = _showLyrics;
      if (!isDesktopDual && _showLyrics) {
        _showQueue = false;
        _showInfo = false;
      }
    });
  }

  void _toggleQueueMode({required bool isDesktopDual}) {
    setState(() {
      _showQueue = !_showQueue;
      if (!isDesktopDual && _showQueue) {
        _showLyrics = false;
        _mobileLyricsOpen = false;
        _showInfo = false;
      }
    });
  }

  void _toggleInfoMode({required bool isDesktopDual}) {
    setState(() {
      _showInfo = !_showInfo;
      if (!isDesktopDual && _showInfo) {
        _showLyrics = false;
        _mobileLyricsOpen = false;
        _showQueue = false;
      }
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
      onFlickNext: () => controller.next(),
      onFlickPrevious: () => controller.previous(),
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

  Widget _inlineActiveLyricPreview(
    BuildContext context, {
    required Color accent,
  }) {
    final lyrics = controller.currentLyrics;
    if (lyrics == null ||
        lyrics.lines.isEmpty ||
        _showLyrics ||
        _mobileLyricsOpen) {
      return const SizedBox.shrink();
    }
    final colors = context.theme.colors;
    return ValueListenableBuilder<PlaybackSnapshot>(
      valueListenable: controller.playbackListenable,
      builder: (context, snapshot, _) {
        final effectivePos = snapshot.position + controller.lyricOffset;
        final activeIdx = lyrics.lines.lastIndexWhere(
          (l) => l.start <= effectivePos,
        );
        if (activeIdx < 0 || activeIdx >= lyrics.lines.length) {
          return const SizedBox.shrink();
        }
        final text = lyrics.lines[activeIdx].text.trim();
        if (text.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: GestureDetector(
            key: const Key('np_inline_active_lyric'),
            onTap: () => _toggleLyricsMode(isDesktopDual: false),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF13151A).withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(FLucideIcons.micVocal, size: 12, color: accent),
                  const SizedBox(width: 6),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        text,
                        key: ValueKey(text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
                  isDesktopDual ? label.toUpperCase() : label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isDesktopDual ? 10 : 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: isDesktopDual ? 0.8 : 0.0,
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
          listenable: controller,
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
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      _lyricsPosition,
                      _seekPreview,
                    ]),
                    builder: (context, _) => LyricsView(
                      lyrics: controller.currentLyrics,
                      position: _seekPreview.value ?? _lyricsPosition.value,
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
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (!_immersiveLyrics)
                    FButton(
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: FButtonVariant.outline,
                      prefix: const Icon(FLucideIcons.refreshCw, size: 13),
                      onPress: controller.refreshLyrics,
                      child: const Flexible(
                        child: Text(
                          'Refresh lyrics',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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
                    child: const Flexible(
                      child: Text(
                        'Providers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _lyricsAndInfoTabs(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tabBodyHeight = math.max(160.0, constraints.maxHeight - 64.0);
        return FTabs(
          key: const ValueKey('now_playing_lyrics_info_tabs'),
          children: [
            FTabEntry(
              label: const Text('Lyrics'),
              child: SizedBox(
                height: tabBodyHeight,
                child: _lyricsPanel(context),
              ),
            ),
            FTabEntry(
              label: const Text('Info'),
              child: SizedBox(
                height: tabBodyHeight,
                child: _infoTabBody(context),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _infoTabBody(BuildContext context) {
    return ListenableBuilder(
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
              SignalPathPanel(controller: controller, track: track),
              const SizedBox(height: 12),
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
    );
  }

  Widget _lyricsAndQueueTabs(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tabBodyHeight = math.max(160.0, constraints.maxHeight - 64.0);
        return FTabs(
          key: const ValueKey('now_playing_tabs'),
          children: [
            FTabEntry(
              label: const Text('Lyrics'),
              child: SizedBox(
                height: tabBodyHeight,
                child: _lyricsPanel(context),
              ),
            ),
            FTabEntry(
              label: const Text('Queue'),
              child: SizedBox(
                height: tabBodyHeight,
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => _queueList(context),
                ),
              ),
            ),
            FTabEntry(
              label: const Text('Info'),
              child: SizedBox(
                height: tabBodyHeight,
                child: _infoTabBody(context),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _queueList(BuildContext context) {
    final queue = controller.queue;
    final colors = context.theme.colors;
    if (queue.tracks.isEmpty && _pendingRemoved == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: FAlert(
            icon: const Icon(FLucideIcons.listMusic),
            title: const Text('Nothing up next'),
            subtitle: const Text(
              'Queue is empty. Start an AI radio mix from your library.',
            ),
          ),
        ),
      );
    }
    final remainingTracks =
        queue.currentIndex >= 0 && queue.currentIndex < queue.tracks.length
        ? queue.tracks.sublist(queue.currentIndex)
        : queue.tracks;
    final remainingDuration = remainingTracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    final finishAt = DateTime.now().add(remainingDuration);
    final finishHour = finishAt.hour.toString().padLeft(2, '0');
    final finishMin = finishAt.minute.toString().padLeft(2, '0');

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${remainingTracks.length} left • ${remainingDuration.inMinutes}m • Finishes at $finishHour:$finishMin',
                key: const Key('queue_finish_time_header'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: colors.mutedForeground,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: FButton(
                  key: const Key('smooth_sequence_queue_button'),
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.ghost,
                  onPress: controller.smoothSequenceQueue,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FLucideIcons.wandSparkles,
                        size: 13,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 5),
                      const Text('Smooth Sequence'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: FButton(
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
                      Icon(
                        FLucideIcons.sparkles,
                        size: 13,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _loadingCopilot
                            ? 'Analyzing Taste...'
                            : 'Suggest Better Songs',
                      ),
                    ],
                  ),
                ),
              ),
              FButton(
                key: const Key('queue_shuffle_upcoming_btn'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                prefix: const Icon(FLucideIcons.shuffle, size: 12),
                onPress: remainingTracks.length > 2
                    ? controller.shuffleUpcoming
                    : null,
                child: const Text('Shuffle Next'),
              ),
              FButton(
                key: const Key('queue_clear_upcoming_btn'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.ghost,
                prefix: const Icon(FLucideIcons.trash2, size: 12),
                onPress: remainingTracks.length > 1
                    ? controller.clearUpcoming
                    : null,
                child: const Text('Clear Next'),
              ),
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
                    Duration? waitDuration;
                    if (queue.currentIndex >= 0 && index > queue.currentIndex) {
                      var acc = Duration.zero;
                      for (var j = queue.currentIndex; j < index; j++) {
                        acc += queue.tracks[j].duration;
                      }
                      final pos = controller.playback.position;
                      acc = acc > pos ? acc - pos : Duration.zero;
                      waitDuration = acc;
                    }
                    final waitLabel = waitDuration == null
                        ? null
                        : (waitDuration.inMinutes < 1
                              ? 'In <1m'
                              : 'In ${waitDuration.inMinutes}m');
                    return Padding(
                      key: ValueKey('${item.sourceId}:${item.id}:$index'),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: GestureDetector(
                        onLongPress: () => showTrackActionSheet(
                          context,
                          controller: controller,
                          track: item,
                          onOpenAlbum: widget.onOpenAlbum,
                          onMoveToNextInQueue: !active
                              ? () => controller.playNext(item)
                              : null,
                          onRemoveFromQueue: () =>
                              _removeQueueWithUndo(index, item),
                        ),
                        child: Container(
                          decoration: active
                              ? BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: colors.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                )
                              : null,
                          child: FTile(
                            title: Text(
                              MetadataCleaner.clean(item.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: active
                                  ? TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                    )
                                  : const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                            ),
                            subtitle: Text(
                              '${MetadataCleaner.clean(item.artist)} • ${_formatDuration(item.duration)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            prefix: TrackArtwork(
                              key: Key('queue_poster_$index'),
                              uri: controller.resolvedArtworkUri(item),
                              thumbnailUri: controller.resolvedThumbnailUri(
                                item,
                              ),
                              size: 44,
                              borderRadius: 10,
                              icon: active
                                  ? FLucideIcons.volume2
                                  : FLucideIcons.disc3,
                              active: active,
                              colorSeed: item.album ?? item.artist,
                            ),
                            suffix: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (active)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: FBadge(
                                      variant: FBadgeVariant.secondary,
                                      child: const Text('NOW'),
                                    ),
                                  )
                                else if (waitLabel != null) ...[
                                  Text(
                                    waitLabel,
                                    key: Key('queue_plays_in_$index'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: colors.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                FButton.icon(
                                  key: Key('queue_item_more_$index'),
                                  variant: FButtonVariant.ghost,
                                  size: FButtonSizeVariant.xs,
                                  onPress: () => showTrackActionSheet(
                                    context,
                                    controller: controller,
                                    track: item,
                                    onOpenAlbum: widget.onOpenAlbum,
                                    onMoveToNextInQueue: !active
                                        ? () => controller.playNext(item)
                                        : null,
                                    onRemoveFromQueue: () =>
                                        _removeQueueWithUndo(index, item),
                                  ),
                                  child: const Icon(
                                    FLucideIcons.ellipsisVertical,
                                    size: 14,
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: index,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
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
                                  onPress: () =>
                                      _removeQueueWithUndo(index, item),
                                  child: const Icon(FLucideIcons.x, size: 14),
                                ),
                              ],
                            ),
                            onPress: () => controller.playAt(index),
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
        if (_pendingRemoved case final removed?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FCard(
              key: const Key('queue_undo_bar'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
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
    if (uri == null) {
      return _placeholderArtwork(context, size: size);
    }
    return TrackArtwork(
      uri: uri,
      thumbnailUri: controller.resolvedThumbnailUri(track),
      size: size,
      borderRadius: 16,
    );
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(FLucideIcons.music2, size: 64, color: colors.mutedForeground),
          if (!controller.onlineArtworkConsent && size >= 140) ...[
            const SizedBox(height: 12),
            FButton(
              key: const Key('fetch_art_pill'),
              size: FButtonSizeVariant.xs,
              mainAxisSize: MainAxisSize.min,
              variant: FButtonVariant.outline,
              prefix: const Icon(FLucideIcons.image, size: 13),
              onPress: () => controller.setOnlineArtworkConsent(true),
              child: const Text('Fetch Art'),
            ),
          ],
        ],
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
        final waveHeight = (w * 0.105).clamp(30.0, 48.0);
        final playSize = (w * 0.18).clamp(54.0, 72.0);
        final skipSize = (playSize * 0.72).clamp(40.0, 52.0);
        final auxSize = (playSize * 0.62).clamp(36.0, 46.0);
        final playIconSize = (playSize * 0.42).clamp(22.0, 30.0);
        final skipIconSize = (skipSize * 0.50).clamp(18.0, 26.0);
        final auxIconSize = (auxSize * 0.45).clamp(16.0, 22.0);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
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
                  GestureDetector(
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
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.foreground.withValues(alpha: 0.85),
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
              const SizedBox(height: 12),
              Row(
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
    return EditorialColorBackdrop(
      seedColor: _seedColor,
      cacheKey: _cacheKey,
      trackNumber: _trackNumber,
      onBuildForTest: widget.onBuildForTest,
    );
  }
}
