import 'dart:async';

import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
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
    super.key,
  });

  final LyricsPayload? lyrics;
  final Duration position;
  final ValueChanged<Duration>? onSeekToLine;

  /// When true, shows the Metrolist-style squircle loading animation instead
  /// of the empty/lyrics content.
  final bool isLoading;

  /// Manual lyric sync offset applied on top of [position].
  final Duration offset;

  /// Called when the user nudges the lyric sync offset (`-100ms` / `+100ms`).
  final ValueChanged<Duration>? onNudgeOffset;

  /// Called when the user resets the lyric sync offset to zero.
  final VoidCallback? onResetOffset;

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

  Duration get _effectivePosition {
    final shifted = widget.position + widget.offset;
    return shifted < Duration.zero ? Duration.zero : shifted;
  }

  @override
  void didUpdateWidget(LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lines = widget.lyrics?.lines ?? const <LyricLine>[];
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
          child: Text(
            'No lyrics available',
            style: TextStyle(color: colors.mutedForeground),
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
              fontSize: 17,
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

    return Column(
      children: [
        if (inMusicBreak)
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 4),
            child: LyricsSquircleLoader(),
          ),
        Expanded(
          child: ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00FFFFFF),
                Color(0xFFFFFFFF),
                Color(0xFFFFFFFF),
                Color(0x00FFFFFF),
              ],
              stops: [0.0, 0.08, 0.92, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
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
        ),
        if (widget.onNudgeOffset != null) _offsetBar(colors),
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
            onPress: () => widget.onNudgeOffset!(
              const Duration(milliseconds: -100),
            ),
            child: const Icon(FLucideIcons.minus, size: 14),
          ),
          GestureDetector(
            onTap: widget.onResetOffset,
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
            onPress: () => widget.onNudgeOffset!(
              const Duration(milliseconds: 100),
            ),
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

    if (!active || !hasWords) {
      final color = active
          ? colors.foreground
          : isPast
              ? colors.mutedForeground.withValues(alpha: 0.45)
              : colors.mutedForeground.withValues(alpha: 0.78);
      return AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        style: TextStyle(
          color: color,
          fontSize: active ? 22 : 17,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          height: active ? 1.65 : 1.6,
          fontFamilyFallback: _fontFallback,
        ),
        child: Text(
          line.text,
          textDirection: direction,
          textAlign: align,
        ),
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
            fontSize: 22,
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
    return RichText(
      textDirection: direction,
      textAlign: align,
      text: TextSpan(children: spans),
    );
  }
}
