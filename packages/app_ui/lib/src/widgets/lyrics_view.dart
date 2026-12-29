import 'dart:async';

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/theme/studio_motion.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/karaoke_lyric_line.dart';
import 'package:app_ui/src/widgets/lyrics_share_dialog.dart';
import 'package:app_ui/src/widgets/morphing_squircle_indicator.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Apple Music / Metrolist-inspired karaoke lyrics view.
///
/// Highlights the active line with large expressive typography, renders
/// word-by-word karaoke fill when word timings exist, auto-scrolls to keep the
/// active line centered, and supports tap-to-seek on any synced line.
///
/// A [LyricsSkeleton] is shown while lyrics are being fetched, the active
/// line is wrapped in a [KaraokeSquircle] highlight (the Metrolist "squircle"
/// karaoke indicator), and a small squircle pulse marks intro music breaks.
class LyricsView extends StatefulWidget {
  const LyricsView({
    required this.lyrics,
    this.position = Duration.zero,
    this.positionListenable,
    this.onSeekToLine,
    this.isLoading = false,
    this.offset = Duration.zero,
    this.onNudgeOffset,
    this.onResetOffset,
    this.onFetchOnline,
    this.onSearchOnline,
    this.initialTitle,
    this.initialArtist,
    this.logger,
    this.displayMode = LyricsDisplayMode.original,
    this.textSize = 1.0,
    this.isSmallScreen = false,
    this.onDisplayModeChanged,
    this.onTextSizeChanged,
    this.trackDuration,
    super.key,
  });

  final LyricsPayload? lyrics;
  final Duration position;
  final ValueListenable<Duration>? positionListenable;
  final Duration? trackDuration;
  final ValueChanged<Duration>? onSeekToLine;
  final VoidCallback? onFetchOnline;
  final Future<void> Function(String title, String? artist)? onSearchOnline;
  final String? initialTitle;
  final String? initialArtist;

  /// Optional logger used to record lyric-level interactions (copy, search).
  final AppLogger? logger;

  /// When true, shows the Metrolist-style squircle loading animation instead
  /// of the empty/lyrics content.
  final bool isLoading;

  /// Manual lyric sync offset applied on top of [position].
  final Duration offset;

  /// Called when the user nudges the lyric sync offset (`-100ms` / `+100ms`).
  final ValueChanged<Duration>? onNudgeOffset;

  /// Called when the user resets the lyric sync offset to zero.
  final VoidCallback? onResetOffset;

  /// Current display mode (original, romanized, translated, withSupplements).
  final LyricsDisplayMode displayMode;

  /// Text size multiplier (0.5 - 2.0).
  final double textSize;

  /// When true, uses a more compact layout suitable for side panels.
  final bool isSmallScreen;

  /// Called when the display mode changes.
  final ValueChanged<LyricsDisplayMode>? onDisplayModeChanged;

  /// Called when the text size changes.
  final ValueChanged<double>? onTextSizeChanged;

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

/// Metrolist-style squircle that pulses while lyrics are being fetched.
class LyricsSquircleLoader extends StatefulWidget {
  const LyricsSquircleLoader({super.key});

  @override
  State<LyricsSquircleLoader> createState() => _LyricsSquircleLoaderState();
}

class _LyricsSquircleLoaderState extends State<LyricsSquircleLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.75, end: 1.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    _opacity = Tween<double>(begin: 0.55, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scale.value,
          child: Opacity(
            opacity: _opacity.value,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MorphingSquircleIndicator(size: 30, color: colors.primary),
                const SizedBox(height: 10),
                Text(
                  'Loading lyrics',
                  style: TextStyle(
                    color: colors.mutedForeground,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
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

class _LyricsMusicProgresser extends StatelessWidget {
  const _LyricsMusicProgresser({
    required this.positionListenable,
    required this.duration,
    required this.accentColor,
    required this.borderColor,
    required this.mutedColor,
    this.onSeek,
  });

  final ValueListenable<Duration> positionListenable;
  final Duration duration;
  final Color accentColor;
  final Color borderColor;
  final Color mutedColor;
  final ValueChanged<Duration>? onSeek;

  static String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 359999);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _seekFromLocalX(double dx, double width) {
    if (onSeek == null || width <= 0 || duration.inMilliseconds <= 0) return;
    final fraction = (dx / width).clamp(0.0, 1.0);
    onSeek!(
      Duration(milliseconds: (duration.inMilliseconds * fraction).round()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return const SizedBox.shrink();

    return ValueListenableBuilder<Duration>(
      valueListenable: positionListenable,
      builder: (context, pos, _) {
        final clampedMs = pos.inMilliseconds.clamp(0, totalMs);
        final fraction = (clampedMs / totalMs).clamp(0.0, 1.0);

        return Padding(
          key: const Key('lyrics_music_progresser'),
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Row(
            children: [
              Text(
                _fmt(Duration(milliseconds: clampedMs)),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: mutedColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      key: const Key('lyrics_music_progresser_bar'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _seekFromLocalX(
                        d.localPosition.dx,
                        constraints.maxWidth,
                      ),
                      onHorizontalDragUpdate: (d) => _seekFromLocalX(
                        d.localPosition.dx,
                        constraints.maxWidth,
                      ),
                      child: SizedBox(
                        height: 22,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 4,
                              width: double.infinity,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(
                                    color: borderColor.withValues(alpha: 0.55),
                                  ),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: fraction,
                                    child: ColoredBox(color: accentColor),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _fmt(duration),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: mutedColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A smooth continuous-corner (superellipse) container that highlights the
/// active karaoke line with the theme primary — or, when built without a
/// [child], the legacy small Metrolist-style dot that pulses on the active
/// karaoke line to mark the live music position.
class KaraokeSquircle extends StatefulWidget {
  const KaraokeSquircle({
    this.active = false,
    this.color,
    this.padding,
    this.child,
    super.key,
  });

  final bool active;
  final Color? color;

  /// Padding applied around [child] inside the highlight container.
  final EdgeInsetsGeometry? padding;

  /// When non-null, the widget renders as the active-line highlight container
  /// wrapping [child]; otherwise it renders the legacy pulsing dot.
  final Widget? child;

  @override
  State<KaraokeSquircle> createState() => _KaraokeSquircleState();
}

class _KaraokeSquircleState extends State<KaraokeSquircle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  /// Only the legacy dot mode drives a pulse ticker; container mode is static
  /// so long lyric lists never spawn a ticker per line.
  bool get _pulses => widget.active && widget.child == null;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (_pulses) _controller.repeat(reverse: true);
    _scale = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    _opacity = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void didUpdateWidget(covariant KaraokeSquircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pulses && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!_pulses && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.theme.colors.primary;
    final child = widget.child;
    if (child != null) {
      return _buildHighlight(context, color, child);
    }
    if (!widget.active) {
      return const SizedBox(width: 20, height: 20);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scale.value,
          child: Opacity(
            opacity: _opacity.value,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 20,
                height: 20,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    border: Border.all(
                      color: color.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Smooth continuous-corner highlight container for the active line.
  Widget _buildHighlight(BuildContext context, Color color, Widget child) {
    final padding =
        widget.padding ??
        const EdgeInsets.symmetric(vertical: 8, horizontal: 10);
    if (!widget.active) {
      return Padding(padding: padding, child: child);
    }
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => DecoratedBox(
          decoration: ShapeDecoration(
            color: color.withValues(alpha: 0.10 + 0.04 * t),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: color.withValues(alpha: 0.18 + 0.17 * t)),
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _LyricsViewState extends State<LyricsView>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  int _lastActiveIndex = -1;
  int _staggerDirection = 1;
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  bool _manualScrollPaused = false;
  bool _showSyncControls = false;
  Timer? _resumeAutoFollowTimer;
  Timer? _offsetRepeatTimer;
  int? _verseActionIndex;
  late final ValueNotifier<Duration> _livePositionNotifier =
      ValueNotifier<Duration>(_effectivePosition);
  late final AnimationController _staggerController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1.0,
  );

  @override
  void initState() {
    super.initState();
    widget.positionListenable?.addListener(_onExternalPositionChanged);
  }

  @override
  void dispose() {
    widget.positionListenable?.removeListener(_onExternalPositionChanged);
    _resumeAutoFollowTimer?.cancel();
    _offsetRepeatTimer?.cancel();
    _staggerController.dispose();
    _livePositionNotifier.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _startOffsetRepeat(Duration step) {
    _offsetRepeatTimer?.cancel();
    _offsetRepeatTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (!mounted) return;
      HapticFeedback.selectionClick();
      widget.onNudgeOffset?.call(step);
    });
  }

  void _stopOffsetRepeat() {
    _offsetRepeatTimer?.cancel();
    _offsetRepeatTimer = null;
  }

  void _scrollToActiveLine(int activeIndex) {
    if (!mounted || _manualScrollPaused || activeIndex < 0) return;
    final ctx = _lineKeys[activeIndex]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: StudioMotion.fastEffectsCurve,
        alignment: 0.38,
      );
    }
  }

  void _pauseAutoFollow() {
    if (!_manualScrollPaused) {
      setState(() => _manualScrollPaused = true);
    }
    _resumeAutoFollowTimer?.cancel();
    _resumeAutoFollowTimer = Timer(const Duration(milliseconds: 4500), () {
      if (!mounted) return;
      setState(() => _manualScrollPaused = false);
      _scrollToActiveLine(_lastActiveIndex);
    });
  }

  void _resumeAutoFollowNow() {
    _resumeAutoFollowTimer?.cancel();
    setState(() => _manualScrollPaused = false);
    _scrollToActiveLine(_lastActiveIndex);
  }

  Future<void> _openManualSearchDialog(BuildContext context) async {
    await showFDialog<void>(
      context: context,
      builder: (dialogCtx, style, animation) => _ManualLyricsSearchDialog(
        style: style,
        animation: animation,
        initialTitle: widget.initialTitle ?? '',
        initialArtist: widget.initialArtist ?? '',
        onSearch: (title, artist) async {
          await widget.onSearchOnline?.call(title, artist);
        },
      ),
    );
  }

  Duration get _effectivePosition {
    final base = widget.positionListenable?.value ?? widget.position;
    final shifted = base + widget.offset;
    return shifted < Duration.zero ? Duration.zero : shifted;
  }

  void _onExternalPositionChanged() {
    if (!mounted) return;
    _livePositionNotifier.value = _effectivePosition;
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];
    final activeIndex = _activeLineIndex(lines);
    if (activeIndex != _lastActiveIndex && activeIndex >= 0) {
      setState(() {
        _syncActiveLineIndex(lines, activeIndex);
      });
    }
  }

  void _syncActiveLineIndex(List<LyricLine> lines, int activeIndex) {
    _staggerDirection = activeIndex >= _lastActiveIndex ? 1 : -1;
    _lastActiveIndex = activeIndex;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _staggerController.forward(from: 0.0);
    } else {
      _staggerController.value = 1.0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToActiveLine(activeIndex);
      if (activeIndex < lines.length) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            _lineDisplayText(lines[activeIndex]),
            Directionality.of(context),
          ),
        );
      }
    });
  }

  /// Resolves the text shown for [line] under the current display mode; also
  /// used to build the share-card lyrics.
  String _lineDisplayText(LyricLine line) => switch (widget.displayMode) {
    LyricsDisplayMode.original => line.text,
    LyricsDisplayMode.romanized => line.romanized ?? line.text,
    LyricsDisplayMode.translated => line.translated ?? line.text,
    LyricsDisplayMode.withSupplements => line.text,
  };

  Future<void> _openShareDialog() async {
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];
    if (lines.isEmpty) return;
    await LyricsShareDialog.show(
      context,
      track: Track(
        id: 'lyrics-share',
        title: widget.initialTitle ?? 'Unknown Title',
        artist: widget.initialArtist ?? 'Unknown Artist',
      ),
      lines: [for (final line in lines) _lineDisplayText(line)],
      accentColor: context.theme.colors.primary,
      logger: widget.logger,
    );
  }

  @override
  void didUpdateWidget(LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionListenable != widget.positionListenable) {
      oldWidget.positionListenable?.removeListener(_onExternalPositionChanged);
      widget.positionListenable?.addListener(_onExternalPositionChanged);
    }
    _livePositionNotifier.value = _effectivePosition;
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];
    // Evict stale line keys for indices beyond the current line count so the
    // map does not grow unboundedly across track changes.
    _lineKeys.removeWhere((index, _) => index >= lines.length);
    final activeIndex = _activeLineIndex(lines);
    if (activeIndex != _lastActiveIndex && activeIndex >= 0) {
      _syncActiveLineIndex(lines, activeIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final smallScreenScale = widget.isSmallScreen ? 0.85 : 1.0;
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];

    if (widget.isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: LyricsSkeleton(),
        ),
      );
    }

    if (lines.isEmpty) {
      final plain = widget.lyrics?.plainText;
      if (plain == null || plain.isEmpty) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No lyrics available',
                  style: TextStyle(
                    color: colors.mutedForeground,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.onFetchOnline != null ||
                    widget.onSearchOnline != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (widget.onFetchOnline != null)
                        FButton(
                          key: const Key('fetch_lyrics_online_btn'),
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          prefix: const Icon(FLucideIcons.globe, size: 14),
                          onPress: widget.onFetchOnline,
                          child: const Flexible(
                            child: Text(
                              'Fetch Online',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      if (widget.onSearchOnline != null)
                        FButton(
                          key: const Key('search_lyrics_online_btn'),
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.outline,
                          prefix: const Icon(FLucideIcons.search, size: 14),
                          onPress: () => _openManualSearchDialog(context),
                          child: const Flexible(
                            child: Text(
                              'Search Lyrics',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      }
      final isPlainRtl = _isRtl(plain);
      return SingleChildScrollView(
        controller: _scrollController,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Text(
            plain,
            textDirection: isPlainRtl ? TextDirection.rtl : TextDirection.ltr,
            textAlign: isPlainRtl ? TextAlign.right : TextAlign.left,
            style: TextStyle(
              color: colors.foreground.withValues(alpha: 0.85),
              fontSize: 17 * widget.textSize * smallScreenScale,
              fontWeight: FontWeight.w500,
              height: 1.75,
              fontFamilyFallback: _fontFallback,
            ),
          ),
        ),
      );
    }

    final activeIndex = _activeLineIndex(lines);
    final inMusicBreak = activeIndex == -1;
    final showOffset =
        widget.onNudgeOffset != null &&
        (_showSyncControls || widget.offset != Duration.zero);
    final offsetMs = widget.offset.inMilliseconds;
    final offsetSign = offsetMs > 0 ? '+' : '';

    return Stack(
      children: [
        Column(
          children: [
            // Lyrics actions header: share is always available for synced lines;
            // sync / display-mode / text-size controls appear with the offset
            // callbacks, as before.
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.onNudgeOffset != null) ...[
                        FButton(
                          key: const Key('lyrics_sync_toggle'),
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: showOffset
                              ? FButtonVariant.primary
                              : FButtonVariant.ghost,
                          onPress: () => setState(
                            () => _showSyncControls = !_showSyncControls,
                          ),
                          child: Text(
                            offsetMs == 0
                                ? 'Sync'
                                : 'Sync $offsetSign${(offsetMs / 1000).toStringAsFixed(1)}s',
                          ),
                        ),
                        // Display mode segmented control (Original / Romanized / Translated)
                        // Only shown when romanized or translated data exists for this track.
                        Builder(
                          builder: (context) {
                            final lines = widget.lyrics?.lines ?? const [];
                            final hasRomanized = lines.any(
                              (l) =>
                                  l.romanized != null &&
                                  l.romanized!.trim().isNotEmpty,
                            );
                            final hasTranslated = lines.any(
                              (l) =>
                                  l.translated != null &&
                                  l.translated!.trim().isNotEmpty,
                            );
                            if (!hasRomanized && !hasTranslated) {
                              return const SizedBox.shrink();
                            }
                            final effectiveMode = switch (widget.displayMode) {
                              LyricsDisplayMode.romanized when !hasRomanized =>
                                LyricsDisplayMode.original,
                              LyricsDisplayMode.translated
                                  when !hasTranslated =>
                                LyricsDisplayMode.original,
                              _ => widget.displayMode,
                            };
                            Widget segButton({
                              required Key key,
                              required String label,
                              required LyricsDisplayMode mode,
                            }) {
                              final selected = effectiveMode == mode;
                              return FButton(
                                key: key,
                                size: FButtonSizeVariant.xs,
                                mainAxisSize: MainAxisSize.min,
                                variant: selected
                                    ? FButtonVariant.primary
                                    : FButtonVariant.outline,
                                onPress: widget.onDisplayModeChanged == null
                                    ? null
                                    : () => widget.onDisplayModeChanged!(mode),
                                child: Text(label),
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.only(left: 4, right: 4),
                              child: Wrap(
                                key: const Key('lyrics_display_mode_segmented'),
                                spacing: 4,
                                children: [
                                  segButton(
                                    key: const Key('lyrics_mode_original'),
                                    label: 'Original',
                                    mode: LyricsDisplayMode.original,
                                  ),
                                  if (hasRomanized)
                                    segButton(
                                      key: const Key('lyrics_mode_romanized'),
                                      label: 'Romanized',
                                      mode: LyricsDisplayMode.romanized,
                                    ),
                                  if (hasTranslated)
                                    segButton(
                                      key: const Key('lyrics_mode_translated'),
                                      label: 'Translated',
                                      mode: LyricsDisplayMode.translated,
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                        // Text size controls
                        FButton.icon(
                          key: const Key('lyrics_text_size_decrease'),
                          size: FButtonSizeVariant.xs,
                          variant: FButtonVariant.ghost,
                          onPress: widget.onTextSizeChanged == null
                              ? null
                              : () => widget.onTextSizeChanged!(
                                  (widget.textSize - 0.1).clamp(0.5, 2.0),
                                ),
                          child: const Icon(FLucideIcons.chevronLeft, size: 14),
                        ),
                        Text(
                          '${(widget.textSize * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        FButton.icon(
                          key: const Key('lyrics_text_size_increase'),
                          size: FButtonSizeVariant.xs,
                          variant: FButtonVariant.ghost,
                          onPress: widget.onTextSizeChanged == null
                              ? null
                              : () => widget.onTextSizeChanged!(
                                  (widget.textSize + 0.1).clamp(0.5, 2.0),
                                ),
                          child: const Icon(
                            FLucideIcons.chevronRight,
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      FButton.icon(
                        key: const Key('lyrics_share_button'),
                        size: FButtonSizeVariant.xs,
                        variant: FButtonVariant.ghost,
                        onPress: _openShareDialog,
                        child: const Icon(FLucideIcons.share2, size: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (inMusicBreak)
              const Padding(
                padding: EdgeInsets.only(top: 12, bottom: 4),
                child: LyricsSquircleLoader(),
              ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: widget.onSeekToLine == null
                    ? null
                    : (details) {
                        final v = details.primaryVelocity ?? 0;
                        if (lines.isEmpty) return;
                        if (v < -250) {
                          final nextIdx = (activeIndex + 1).clamp(
                            0,
                            lines.length - 1,
                          );
                          HapticFeedback.selectionClick();
                          widget.onSeekToLine!(lines[nextIdx].start);
                        } else if (v > 250) {
                          final prevIdx =
                              (activeIndex <= 0 ? 0 : activeIndex - 1).clamp(
                                0,
                                lines.length - 1,
                              );
                          HapticFeedback.selectionClick();
                          widget.onSeekToLine!(lines[prevIdx].start);
                        }
                      },
                child: Stack(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final edgePad = (constraints.maxHeight * 0.36).clamp(
                          24.0,
                          240.0,
                        );
                        return NotificationListener<UserScrollNotification>(
                          onNotification: (notification) {
                            if (notification.direction !=
                                ScrollDirection.idle) {
                              _pauseAutoFollow();
                            }
                            return false;
                          },
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: edgePad,
                            ),
                            itemCount: lines.length,
                            itemBuilder: (context, index) {
                              final line = lines[index];
                              final active = index == activeIndex;
                              final key = _lineKeys.putIfAbsent(
                                index,
                                GlobalKey.new,
                              );

                              final nextStart = index + 1 < lines.length
                                  ? lines[index + 1].start
                                  : null;
                              final lineEnd = line.end ?? line.start;
                              final gapDuration = nextStart != null
                                  ? nextStart - lineEnd
                                  : Duration.zero;
                              final inIntroGap =
                                  index == 0 &&
                                  line.start > const Duration(seconds: 3) &&
                                  _effectivePosition < line.start;
                              final inInterludeGap =
                                  nextStart != null &&
                                  gapDuration >
                                      const Duration(milliseconds: 3500) &&
                                  _effectivePosition > lineEnd &&
                                  _effectivePosition < nextStart;
                              final trackDur = widget.trackDuration;
                              final inOutroGap =
                                  index == lines.length - 1 &&
                                  trackDur != null &&
                                  trackDur - lineEnd >
                                      const Duration(seconds: 4) &&
                                  _effectivePosition >= lineEnd &&
                                  _effectivePosition < trackDur;

                              final karaokeLine = KaraokeLyricLine(
                                key: key,
                                line: line,
                                isActive: active,
                                positionListenable: _livePositionNotifier,
                                fontSize: 22.0 * widget.textSize,
                                displayMode: widget.displayMode,
                                onTap: widget.onSeekToLine == null
                                    ? null
                                    : () {
                                        if (_verseActionIndex != null) {
                                          setState(
                                            () => _verseActionIndex = null,
                                          );
                                        }
                                        widget.onSeekToLine!(line.start);
                                      },
                                activeWrapper: (child) => KaraokeSquircle(
                                  active: true,
                                  color: colors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 10,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        child: AudioEqualizerBars(
                                          isPlaying: true,
                                          color: colors.primary,
                                          size: 14,
                                        ),
                                      ),
                                      Expanded(child: child),
                                    ],
                                  ),
                                ),
                              );

                              final distance = (index - activeIndex).abs();
                              final staggeredLine =
                                  (distance <= 12 &&
                                      !MediaQuery.disableAnimationsOf(context))
                                  ? AnimatedBuilder(
                                      animation: _staggerController,
                                      builder: (context, child) {
                                        final settled =
                                            StudioMotion.staggeredLyricProgress(
                                              _staggerController.value,
                                              distanceFromActive: distance,
                                            );
                                        final dy =
                                            _staggerDirection *
                                            (1.0 - settled) *
                                            (4.0 + distance * 0.75);
                                        return Transform.translate(
                                          offset: Offset(0, dy),
                                          child: child,
                                        );
                                      },
                                      child: karaokeLine,
                                    )
                                  : karaokeLine;

                              return GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onLongPress: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _verseActionIndex = index);
                                },
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_verseActionIndex == index)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Wrap(
                                          key: const Key(
                                            'lyrics_verse_action_bar',
                                          ),
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            FButton(
                                              key: const Key(
                                                'lyrics_verse_copy',
                                              ),
                                              size: FButtonSizeVariant.xs,
                                              variant: FButtonVariant.secondary,
                                              onPress: () {
                                                widget.logger?.info(
                                                  'Lyrics: copied line to clipboard',
                                                );
                                                unawaited(
                                                  Clipboard.setData(
                                                    ClipboardData(
                                                      text: line.text,
                                                    ),
                                                  ),
                                                );
                                                setState(
                                                  () =>
                                                      _verseActionIndex = null,
                                                );
                                              },
                                              child: const Text('Copy'),
                                            ),
                                            FButton(
                                              key: const Key(
                                                'lyrics_verse_share',
                                              ),
                                              size: FButtonSizeVariant.xs,
                                              variant: FButtonVariant.secondary,
                                              onPress: () {
                                                setState(
                                                  () =>
                                                      _verseActionIndex = null,
                                                );
                                                unawaited(_openShareDialog());
                                              },
                                              child: const Text('Share'),
                                            ),
                                            if (widget.onNudgeOffset != null)
                                              FButton(
                                                key: const Key(
                                                  'lyrics_verse_sync_now',
                                                ),
                                                size: FButtonSizeVariant.xs,
                                                variant: FButtonVariant.primary,
                                                onPress: () {
                                                  final delta =
                                                      _effectivePosition -
                                                      line.start;
                                                  widget.onNudgeOffset!(delta);
                                                  setState(
                                                    () => _verseActionIndex =
                                                        null,
                                                  );
                                                },
                                                child: const Text(
                                                  'Sync Line to Now',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    if (inIntroGap)
                                      _InstrumentalCountdownBar(
                                        key: const Key(
                                          'lyrics_intro_countdown',
                                        ),
                                        label: 'Intro',
                                        start: Duration.zero,
                                        end: line.start,
                                        positionListenable:
                                            _livePositionNotifier,
                                        offset: widget.offset,
                                        accentColor: colors.primary,
                                        borderColor: colors.border,
                                        mutedColor: colors.mutedForeground,
                                        showSquircle: false,
                                      ),
                                    staggeredLine,
                                    if (inInterludeGap)
                                      _InstrumentalCountdownBar(
                                        key: ValueKey('interlude_$index'),
                                        label: 'Instrumental',
                                        start: lineEnd,
                                        end: nextStart,
                                        positionListenable:
                                            _livePositionNotifier,
                                        offset: widget.offset,
                                        accentColor: colors.primary,
                                        borderColor: colors.border,
                                        mutedColor: colors.mutedForeground,
                                      ),
                                    if (inOutroGap)
                                      _InstrumentalCountdownBar(
                                        key: const Key(
                                          'lyrics_outro_countdown',
                                        ),
                                        label: 'Outro',
                                        start: lineEnd,
                                        end: trackDur,
                                        positionListenable:
                                            _livePositionNotifier,
                                        offset: widget.offset,
                                        accentColor: colors.primary,
                                        borderColor: colors.border,
                                        mutedColor: colors.mutedForeground,
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                    if (_manualScrollPaused)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Center(
                          child: FButton(
                            key: const Key('lyrics_resume_sync_btn'),
                            variant: FButtonVariant.secondary,
                            size: FButtonSizeVariant.sm,
                            prefix: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.primary,
                              ),
                            ),
                            onPress: _resumeAutoFollowNow,
                            child: Text(
                              activeIndex >= 0
                                  ? 'Sync to Now • ${lines[activeIndex].text}'
                                  : 'Sync to Now',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.trackDuration != null &&
                widget.trackDuration! > Duration.zero)
              _LyricsMusicProgresser(
                positionListenable: _livePositionNotifier,
                duration: widget.trackDuration!,
                accentColor: colors.primary,
                borderColor: colors.border,
                mutedColor: colors.mutedForeground,
                onSeek: widget.onSeekToLine,
              ),
            if (showOffset) _offsetBar(colors),
          ],
        ),
        Positioned(
          key: const Key('lyrics_fade_top'),
          top: 0,
          left: 0,
          right: 0,
          height: 64,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.background,
                    colors.background.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          key: const Key('lyrics_fade_bottom'),
          bottom: 0,
          left: 0,
          right: 0,
          height: 64,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    colors.background,
                    colors.background.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _offsetBar(FColors colors) {
    final ms = widget.offset.inMilliseconds;
    final sign = ms > 0 ? '+' : '';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onLongPressStart: (_) =>
                _startOffsetRepeat(const Duration(milliseconds: -250)),
            onLongPressEnd: (_) => _stopOffsetRepeat(),
            onLongPressCancel: _stopOffsetRepeat,
            child: FButton.icon(
              key: const Key('lyric_offset_minus'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: () {
                HapticFeedback.selectionClick();
                widget.onNudgeOffset!(const Duration(milliseconds: -100));
              },
              child: const Icon(FLucideIcons.minus, size: 14),
            ),
          ),
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onResetOffset?.call();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Sync $sign${(ms / 1000).toStringAsFixed(1)}s',
                style: TextStyle(fontSize: 11, color: colors.mutedForeground),
              ),
            ),
          ),
          GestureDetector(
            onLongPressStart: (_) =>
                _startOffsetRepeat(const Duration(milliseconds: 250)),
            onLongPressEnd: (_) => _stopOffsetRepeat(),
            onLongPressCancel: _stopOffsetRepeat,
            child: FButton.icon(
              key: const Key('lyric_offset_plus'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: () {
                HapticFeedback.selectionClick();
                widget.onNudgeOffset!(const Duration(milliseconds: 100));
              },
              child: const Icon(FLucideIcons.plus, size: 14),
            ),
          ),
        ],
      ),
    );
  }

  static final _rtlScript = RegExp(
    r'[\u0590-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static const _fontFallback = <String>[
    'Noto Sans',
    'Noto Sans Devanagari',
    'Noto Sans Arabic',
    'Noto Sans CJK SC',
    'Roboto',
  ];

  bool _isRtl(String text) => _rtlScript.hasMatch(text);

  int _activeLineIndex(List<LyricLine> lines) {
    final pos = _effectivePosition;
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.start <= pos && (line.end == null || pos < line.end!)) {
        active = i;
      } else if (line.start > pos) {
        break;
      }
    }
    return active;
  }
}

class _ManualLyricsSearchDialog extends StatefulWidget {
  const _ManualLyricsSearchDialog({
    required this.style,
    required this.animation,
    required this.initialTitle,
    required this.initialArtist,
    required this.onSearch,
  });

  final FDialogStyle style;
  final Animation<double> animation;
  final String initialTitle;
  final String initialArtist;
  final Future<void> Function(String title, String? artist) onSearch;

  @override
  State<_ManualLyricsSearchDialog> createState() =>
      _ManualLyricsSearchDialogState();
}

class _ManualLyricsSearchDialogState extends State<_ManualLyricsSearchDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  bool _searching = false;

  static String _cleanQuery(String raw) {
    var v = raw.replaceAll('_', ' ').trim();
    v = v.replaceAll(
      RegExp(r'\.(?:mp3|flac|wav|m4a|aac|ogg|opus|wma)$', caseSensitive: false),
      '',
    );
    v = v.replaceFirst(RegExp(r'^\d{1,3}[\s._-]+'), '');
    v = v.replaceAll(
      RegExp(
        r'(?:https?://)?(?:www\.)?[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:com|net|org|in|co|io|info|se|pk|me|fm|club|cc|xyz)(?:/\S*)?',
        caseSensitive: false,
      ),
      '',
    );
    v = v.replaceAll(RegExp(r'\([^)]*\)'), '');
    v = v.replaceAll(RegExp(r'\[[^\]]*\]'), '');
    v = v.replaceAll(RegExp(r'\{[^}]*\}'), '');
    v = v.replaceAll(
      RegExp(r'\s*(?:feat\.?|ft\.?|featuring)\s+.*', caseSensitive: false),
      '',
    );
    v = v.replaceAll(RegExp(r'\s*-\s*[^-]*$'), '');
    return v.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: _cleanQuery(widget.initialTitle));
    _artistCtrl = TextEditingController(
      text: _cleanQuery(widget.initialArtist),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: GlassSurface(
            borderRadius: BorderRadius.circular(20),
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Search Online Lyrics',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Extra website names, brackets, and file tags are stripped automatically.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FTextField(
                    control: FTextFieldControl.managed(controller: _titleCtrl),
                    label: const Text('Track Title'),
                    hint: 'Enter song title',
                  ),
                  const SizedBox(height: 10),
                  FTextField(
                    control: FTextFieldControl.managed(controller: _artistCtrl),
                    label: const Text('Artist (optional)'),
                    hint: 'Enter artist name',
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      FButton(
                        variant: FButtonVariant.ghost,
                        mainAxisSize: MainAxisSize.min,
                        onPress: () {
                          _titleCtrl.text = _cleanQuery(_titleCtrl.text);
                          _artistCtrl.text = _cleanQuery(_artistCtrl.text);
                        },
                        child: const Text('Clean Tags'),
                      ),
                      FButton(
                        variant: FButtonVariant.outline,
                        mainAxisSize: MainAxisSize.min,
                        onPress: _searching
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      FButton(
                        key: const Key('submit_manual_lyrics_search_btn'),
                        mainAxisSize: MainAxisSize.min,
                        onPress: _searching
                            ? null
                            : () async {
                                final title = _titleCtrl.text.trim();
                                final artist = _artistCtrl.text.trim();
                                if (title.isEmpty) return;
                                setState(() => _searching = true);
                                await widget.onSearch(
                                  title,
                                  artist.isEmpty ? null : artist,
                                );
                                if (!context.mounted) return;
                                Navigator.of(context).pop();
                              },
                        child: Text(_searching ? 'Searching...' : 'Search'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InstrumentalCountdownBar extends StatelessWidget {
  const _InstrumentalCountdownBar({
    required this.label,
    required this.start,
    required this.end,
    required this.positionListenable,
    required this.offset,
    required this.accentColor,
    required this.borderColor,
    required this.mutedColor,
    this.showSquircle = true,
    super.key,
  });

  final String label;
  final Duration start;
  final Duration end;
  final ValueListenable<Duration> positionListenable;
  final Duration offset;
  final Color accentColor;
  final Color borderColor;
  final Color mutedColor;
  final bool showSquircle;

  @override
  Widget build(BuildContext context) {
    final totalMs = (end - start).inMilliseconds;
    if (totalMs <= 0) return const SizedBox.shrink();

    return ValueListenableBuilder<Duration>(
      valueListenable: positionListenable,
      builder: (context, pos, _) {
        final effective = pos + offset;
        final elapsedMs = (effective - start).inMilliseconds.clamp(0, totalMs);
        final remainingMs = (totalMs - elapsedMs).clamp(0, totalMs);
        final progress = (elapsedMs / totalMs).clamp(0.0, 1.0);
        final remainingSec = (remainingMs / 1000.0).ceil();
        final isFinalCountdown = remainingMs <= 3000 && remainingMs > 0;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              if (showSquircle) ...[
                MorphingSquircleIndicator(
                  size: 28,
                  color: accentColor,
                  isCountdown: isFinalCountdown,
                  progress: progress,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isFinalCountdown ? '$label • $remainingSec' : label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: isFinalCountdown ? accentColor : mutedColor,
                          ),
                        ),
                        Text(
                          '${remainingSec}s',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isFinalCountdown ? accentColor : mutedColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 4,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: borderColor),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: progress,
                              child: ColoredBox(color: accentColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
