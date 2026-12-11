import 'dart:async';

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:core_domain/core_domain.dart';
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
/// A [LyricsSquircleLoader] is shown while lyrics are being fetched, and a
/// small [KaraokeSquircle] pulses on the active line to mark the live music
/// position (the Metrolist "squircle" karaoke indicator).
class LyricsView extends StatefulWidget {
  const LyricsView({
    required this.lyrics,
    required this.position,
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
    super.key,
  });

  final LyricsPayload? lyrics;
  final Duration position;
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary,
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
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

/// A small Metrolist-style squircle that pulses on the active karaoke line
/// to mark the live music position.
class KaraokeSquircle extends StatefulWidget {
  const KaraokeSquircle({this.active = false, this.color, super.key});

  final bool active;
  final Color? color;

  @override
  State<KaraokeSquircle> createState() => _KaraokeSquircleState();
}

class _KaraokeSquircleState extends State<KaraokeSquircle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    _opacity = Tween<double>(begin: 0.5, end: 1.0).animate(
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
    final color = widget.color ?? context.theme.colors.primary;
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
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  int _lastActiveIndex = -1;
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  bool _manualScrollPaused = false;
  bool _showSyncControls = false;
  Timer? _resumeAutoFollowTimer;

  @override
  void dispose() {
    _resumeAutoFollowTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToActiveLine(int activeIndex) {
    if (!mounted || _manualScrollPaused || activeIndex < 0) return;
    final ctx = _lineKeys[activeIndex]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
        alignment: 0.38,
      );
    }
  }

  void _pauseAutoFollow() {
    _manualScrollPaused = true;
    _resumeAutoFollowTimer?.cancel();
    _resumeAutoFollowTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _manualScrollPaused = false;
      _scrollToActiveLine(_lastActiveIndex);
    });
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
    final shifted = widget.position + widget.offset;
    return shifted < Duration.zero ? Duration.zero : shifted;
  }

  String _modeLabel(LyricsDisplayMode mode) {
    switch (mode) {
      case LyricsDisplayMode.original:
        return 'Original';
      case LyricsDisplayMode.withSupplements:
        return 'Supplements';
      case LyricsDisplayMode.romanized:
        return 'Romanized';
      case LyricsDisplayMode.translated:
        return 'Translated';
    }
  }

  @override
  void didUpdateWidget(LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];
    // Evict stale line keys for indices beyond the current line count so the
    // map does not grow unboundedly across track changes.
    _lineKeys.removeWhere((index, _) => index >= lines.length);
    final activeIndex = _activeLineIndex(lines);
    if (activeIndex != _lastActiveIndex && activeIndex >= 0) {
      _lastActiveIndex = activeIndex;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToActiveLine(activeIndex),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final smallScreenScale = widget.isSmallScreen ? 0.85 : 1.0;
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];

    if (widget.isLoading) {
      return Center(
        child: LyricsSquircleLoader(),
      );
    }

    if (lines.isEmpty) {
      final plain = widget.lyrics?.plainText;
      if (plain == null || plain.isEmpty) {
        return Center(
          child: Padding(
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
        if (widget.onNudgeOffset != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FButton(
                  key: const Key('lyrics_sync_toggle'),
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: showOffset
                      ? FButtonVariant.primary
                      : FButtonVariant.ghost,
                  onPress: () =>
                      setState(() => _showSyncControls = !_showSyncControls),
                  child: Text(
                    offsetMs == 0
                        ? 'Sync'
                        : 'Sync $offsetSign${(offsetMs / 1000).toStringAsFixed(1)}s',
                  ),
                ),
                // Display mode toggle (original / romanized / translated / supplements)
                if (widget.displayMode != LyricsDisplayMode.original ||
                    (widget.lyrics?.lines.any(
                      (l) => l.romanized != null || l.translated != null,
                    ) ?? false))
                  FButton(
                    key: const Key('lyrics_display_mode_btn'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.outline,
                    onPress: widget.onDisplayModeChanged == null
                        ? null
                        : () {
                            final next = switch (widget.displayMode) {
                              LyricsDisplayMode.original =>
                                  LyricsDisplayMode.withSupplements,
                              LyricsDisplayMode.withSupplements =>
                                  LyricsDisplayMode.romanized,
                              LyricsDisplayMode.romanized =>
                                  LyricsDisplayMode.translated,
                              LyricsDisplayMode.translated =>
                                  LyricsDisplayMode.original,
                            };
                            widget.onDisplayModeChanged!(next);
                          },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(FLucideIcons.languages, size: 12),
                        const SizedBox(width: 6),
                        Text(_modeLabel(widget.displayMode)),
                      ],
                    ),
                  ),
                // Text size controls
                FButton.icon(
                  key: const Key('lyrics_text_size_decrease'),
                  size: FButtonSizeVariant.xs,
                  variant: FButtonVariant.ghost,
                  onPress: widget.onTextSizeChanged == null
                      ? null
                      : () => widget.onTextSizeChanged!(
                          (widget.textSize - 0.1).clamp(0.5, 2.0)),
                  child: const Icon(FLucideIcons.chevronLeft, size: 14),
                ),
                Text(
                  '${(widget.textSize * 100).round()}%',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
                FButton.icon(
                  key: const Key('lyrics_text_size_increase'),
                  size: FButtonSizeVariant.xs,
                  variant: FButtonVariant.ghost,
                  onPress: widget.onTextSizeChanged == null
                      ? null
                      : () => widget.onTextSizeChanged!(
                          (widget.textSize + 0.1).clamp(0.5, 2.0)),
                  child: const Icon(FLucideIcons.chevronRight, size: 14),
                ),
              ],
            ),
          ),
        if (inMusicBreak)
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 4),
            child: LyricsSquircleLoader(),
          ),
        Expanded(
          child: NotificationListener<UserScrollNotification>(
            onNotification: (notification) {
              if (notification.direction != ScrollDirection.idle) {
                _pauseAutoFollow();
              }
              return false;
            },
            child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                itemCount: lines.length,
                itemBuilder: (context, index) {
                  final line = lines[index];
                  final active = index == activeIndex;
                  final isPast = activeIndex >= 0
                      ? index < activeIndex
                      : line.start < _effectivePosition;
                  final key = _lineKeys.putIfAbsent(index, GlobalKey.new);

                  return GestureDetector(
                    key: key,
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onSeekToLine == null
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            widget.onSeekToLine!(line.start);
                          },
                    onLongPress: () {
                      HapticFeedback.selectionClick();
                      widget.logger?.info('Lyrics: copied line to clipboard');
                      unawaited(Clipboard.setData(ClipboardData(text: line.text)));
                    },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    decoration: active
                        ? BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          )
                        : null,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (active)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: AudioEqualizerBars(
                              isPlaying: true,
                              color: colors.primary,
                              size: 14,
                            ),
                          ),
                        Expanded(
                          child: _buildLine(
                            line,
                            active: active,
                            isPast: isPast,
                            colors: colors,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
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
          FButton.icon(
            key: const Key('lyric_offset_minus'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.xs,
            onPress: () {
              HapticFeedback.selectionClick();
              widget.onNudgeOffset!(const Duration(milliseconds: -100));
            },
            child: const Icon(FLucideIcons.minus, size: 14),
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
          FButton.icon(
            key: const Key('lyric_offset_plus'),
            variant: FButtonVariant.ghost,
            size: FButtonSizeVariant.xs,
            onPress: () {
              HapticFeedback.selectionClick();
              widget.onNudgeOffset!(const Duration(milliseconds: 100));
            },
            child: const Icon(FLucideIcons.plus, size: 14),
          ),
        ],
      ),
    );
  }

  static final _rtlScript = RegExp(r'[\u0590-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');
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

  int _activeWordIndex(LyricLine line) {
    final pos = _effectivePosition;
    var active = -1;
    for (var i = 0; i < line.words.length; i++) {
      final word = line.words[i];
      if (word.start <= pos && pos < word.end) {
        active = i;
      } else if (word.start > pos) {
        break;
      }
    }
    return active;
  }

  Widget _buildLine(
    LyricLine line, {
    required bool active,
    required bool isPast,
    required FColors colors,
  }) {
    final hasWords = line.words.isNotEmpty;
    final activeWord = active ? _activeWordIndex(line) : -1;
    final isRtl = _isRtl(line.text);
    final direction = isRtl ? TextDirection.rtl : TextDirection.ltr;
    final align = isRtl ? TextAlign.right : TextAlign.left;

    // Determine which text to show based on display mode.
    final displayText = switch (widget.displayMode) {
      LyricsDisplayMode.original => line.text,
      LyricsDisplayMode.romanized => line.romanized ?? line.text,
      LyricsDisplayMode.translated => line.translated ?? line.text,
      LyricsDisplayMode.withSupplements => line.text,
    };

    // Supplemental text shown below primary line in withSupplements mode.
    final supplementText = switch (widget.displayMode) {
      LyricsDisplayMode.withSupplements =>
          line.romanized ?? line.translated,
      _ => null,
    };

    final smallScreenScale = widget.isSmallScreen ? 0.85 : 1.0;
    final baseFontSize = 17.0 * widget.textSize * smallScreenScale;
    final activeFontSize = 23.0 * widget.textSize * smallScreenScale;
    final wordFontSize = 22.0 * widget.textSize * smallScreenScale;

    if (!active || !hasWords) {
      final color = active
          ? colors.foreground
          : isPast
              ? colors.mutedForeground.withValues(alpha: 0.38)
              : colors.mutedForeground.withValues(alpha: 0.72);
      final textWidget = AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        style: TextStyle(
          color: color,
          fontSize: active ? activeFontSize : baseFontSize,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          height: 1.65,
          fontFamilyFallback: _fontFallback,
        ),
        child: Text(
          displayText,
          textDirection: direction,
          textAlign: align,
        ),
      );
      if (!active) return textWidget;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
            child: textWidget,
          ),
          if (supplementText != null && supplementText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                left: 14,
                right: 14,
                top: 4,
                bottom: 10,
              ),
              child: Text(
                supplementText,
                style: TextStyle(
                  fontSize: baseFontSize * 0.65,
                  fontWeight: FontWeight.w500,
                  color: colors.primary.withValues(alpha: 0.6),
                  height: 1.4,
                  fontFamilyFallback: _fontFallback,
                ),
                textDirection: direction,
                textAlign: align,
              ),
            ),
        ],
      );
    }

    final spans = <InlineSpan>[];
    for (var i = 0; i < line.words.length; i++) {
      final word = line.words[i];
      final wordActive = i == activeWord;
      final wordSung = word.end <= _effectivePosition;
      final isLast = i == line.words.length - 1;
      spans.add(
        TextSpan(
          text: isLast ? word.text : '${word.text} ',
          style: TextStyle(
            fontSize: wordFontSize,
            height: 1.65,
            fontFamilyFallback: _fontFallback,
            color: wordActive
                ? colors.primary
                : wordSung
                    ? colors.foreground
                    : colors.mutedForeground.withValues(alpha: 0.7),
            fontWeight: wordActive ? FontWeight.w800 : FontWeight.w700,
            background: wordActive
                ? (Paint()..color = colors.primary.withValues(alpha: 0.18))
                : null,
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          textDirection: direction,
          textAlign: align,
          text: TextSpan(children: spans),
        ),
        if (supplementText != null && supplementText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(
              left: 14,
              right: 14,
              top: 4,
              bottom: 10,
            ),
            child: Text(
              supplementText,
              style: TextStyle(
                fontSize: baseFontSize * 0.65,
                fontWeight: FontWeight.w500,
                color: colors.primary.withValues(alpha: 0.6),
                height: 1.4,
                fontFamilyFallback: _fontFallback,
              ),
              textDirection: direction,
              textAlign: align,
            ),
          ),
      ],
    );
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
    _artistCtrl = TextEditingController(text: _cleanQuery(widget.initialArtist));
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
