import 'dart:async';
import 'dart:math' as math;

import 'package:app_ui/src/theme/editorial_typography.dart';
import 'package:app_ui/src/widgets/morphing_squircle_indicator.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 90 FPS kinetic editorial lyric-video shot engine.
///
/// Renders 2-3 intentionally wrapped display lines for the active phrase with
/// raw serif typography (zero `KaraokeSquircle` box), 1 soft ghost line,
/// word-by-word `LinearGradient` paint illumination, lateral micro-drift,
/// instrumental bridge `MorphingSquircleIndicator` (`gap > 3.5s`), and
/// optional warm-gold underline when `goldenLineIndex` matches.
class CinemaLyricStage extends StatefulWidget {
  const CinemaLyricStage({
    required this.lyrics,
    required this.positionListenable,
    required this.accentColor,
    this.seekPreviewListenable,
    this.lyricOffset = Duration.zero,
    this.trackDuration = Duration.zero,
    this.moodSpec = LyricVideoMoodSpec.cinemaEditorial,
    this.textAlign = TextAlign.left,
    this.fontSize = 26.0,
    this.goldenLineIndex,
    this.isPlaying = true,
    this.onToggleGoldenLine,
    this.onCreateLyricPosterCard,
    super.key,
  });

  final LyricsPayload? lyrics;
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration?>? seekPreviewListenable;
  final Duration lyricOffset;
  final Duration trackDuration;
  final Color accentColor;
  final LyricVideoMoodSpec moodSpec;
  final TextAlign textAlign;
  final double fontSize;
  final int? goldenLineIndex;
  final bool isPlaying;
  final ValueChanged<int>? onToggleGoldenLine;
  final ValueChanged<int>? onCreateLyricPosterCard;

  static const Duration _bridgeThreshold = Duration(milliseconds: 3500);
  static const Color _goldenUnderlineColor = Color(0xFFE9C46A);

  /// Wraps [raw] cleanly into 2-3 balanced lines for kinetic poster framing.
  static String formatDisplayPhrase(String raw, {bool lowercase = false}) {
    final normalized = (lowercase ? raw.toLowerCase() : raw)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) return '';
    final words = normalized.split(' ');
    if (words.length <= 3) return words.join(' ');
    final targetLines = words.length >= 8 ? 3 : 2;
    final perLine = (words.length / targetLines).ceil();
    final lines = <String>[];
    for (var i = 0; i < words.length; i += perLine) {
      lines.add(
        words.sublist(i, math.min(i + perLine, words.length)).join(' '),
      );
    }
    return lines.join('\n');
  }

  @override
  State<CinemaLyricStage> createState() => _CinemaLyricStageState();
}

enum _CinemaCueKind { none, bridge, phrase }

final class _CinemaCue {
  const _CinemaCue.none()
    : kind = _CinemaCueKind.none,
      activeIdx = -1,
      bridgeStart = Duration.zero,
      bridgeEnd = Duration.zero;

  const _CinemaCue.bridge(this.bridgeStart, this.bridgeEnd)
    : kind = _CinemaCueKind.bridge,
      activeIdx = -1;

  const _CinemaCue.phrase(this.activeIdx)
    : kind = _CinemaCueKind.phrase,
      bridgeStart = Duration.zero,
      bridgeEnd = Duration.zero;

  final _CinemaCueKind kind;
  final int activeIdx;
  final Duration bridgeStart;
  final Duration bridgeEnd;

  @override
  bool operator ==(Object other) =>
      other is _CinemaCue &&
      other.kind == kind &&
      other.activeIdx == activeIdx &&
      other.bridgeStart == bridgeStart &&
      other.bridgeEnd == bridgeEnd;

  @override
  int get hashCode => Object.hash(kind, activeIdx, bridgeStart, bridgeEnd);
}

class _CinemaLyricStageState extends State<CinemaLyricStage> {
  final ValueNotifier<double> _bridgeProgress = ValueNotifier<double>(0.0);
  _CinemaCue _cue = const _CinemaCue.none();
  bool _exitingBridge = false;
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();
    _attachListeners(null);
    _evaluatePosition(notify: false);
  }

  @override
  void didUpdateWidget(covariant CinemaLyricStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionListenable != widget.positionListenable ||
        oldWidget.seekPreviewListenable != widget.seekPreviewListenable) {
      _detachListeners(oldWidget);
      _attachListeners(oldWidget);
    }
    _evaluatePosition(notify: false);
  }

  void _attachListeners(CinemaLyricStage? _) {
    widget.positionListenable.addListener(_onTick);
    widget.seekPreviewListenable?.addListener(_onTick);
  }

  void _detachListeners(CinemaLyricStage target) {
    target.positionListenable.removeListener(_onTick);
    target.seekPreviewListenable?.removeListener(_onTick);
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _detachListeners(widget);
    _bridgeProgress.dispose();
    super.dispose();
  }

  void _onTick() => _evaluatePosition(notify: true);

  void _evaluatePosition({required bool notify}) {
    final payload = widget.lyrics;
    if (payload == null || payload.lines.isEmpty) {
      _updateCue(const _CinemaCue.none(), notify: notify);
      return;
    }

    final rawPos =
        widget.seekPreviewListenable?.value ?? widget.positionListenable.value;
    final pos = rawPos + widget.lyricOffset;
    final lines = payload.lines;

    _CinemaCue nextCue = const _CinemaCue.none();
    final firstLine = lines.first;
    if (firstLine.start > CinemaLyricStage._bridgeThreshold &&
        pos < firstLine.start) {
      nextCue = _CinemaCue.bridge(Duration.zero, firstLine.start);
    } else {
      final activeIdx = lines.lastIndexWhere((l) => l.start <= pos);
      if (activeIdx >= 0) {
        final activeLine = lines[activeIdx];
        final nextLine = activeIdx + 1 < lines.length
            ? lines[activeIdx + 1]
            : null;
        final lineEnd =
            activeLine.end ??
            nextLine?.start ??
            (widget.trackDuration > activeLine.start
                ? widget.trackDuration
                : activeLine.start + const Duration(seconds: 4));
        if (nextLine != null &&
            activeLine.end != null &&
            nextLine.start - activeLine.end! >
                CinemaLyricStage._bridgeThreshold &&
            pos > activeLine.end! &&
            pos < nextLine.start) {
          nextCue = _CinemaCue.bridge(activeLine.end!, nextLine.start);
        } else if (nextLine == null &&
            widget.trackDuration >
                lineEnd + CinemaLyricStage._bridgeThreshold &&
            pos > lineEnd) {
          nextCue = _CinemaCue.bridge(lineEnd, widget.trackDuration);
        } else {
          nextCue = _CinemaCue.phrase(activeIdx);
        }
      }
    }

    if (nextCue.kind == _CinemaCueKind.bridge) {
      final spanMs = (nextCue.bridgeEnd - nextCue.bridgeStart).inMilliseconds;
      final elapsedMs = (pos - nextCue.bridgeStart).inMilliseconds;
      _bridgeProgress.value = spanMs > 0
          ? (elapsedMs / spanMs).clamp(0.0, 1.0)
          : 0.0;
    }

    _updateCue(nextCue, notify: notify);
  }

  void _updateCue(_CinemaCue nextCue, {required bool notify}) {
    if (nextCue == _cue) return;
    final wasBridge = _cue.kind == _CinemaCueKind.bridge;
    final isBridge = nextCue.kind == _CinemaCueKind.bridge;
    _cue = nextCue;

    if (wasBridge && !isBridge && notify && mounted) {
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!disableAnimations) {
        _exitTimer?.cancel();
        _exitingBridge = true;
        _exitTimer = Timer(const Duration(milliseconds: 800), () {
          if (mounted) {
            setState(() => _exitingBridge = false);
          }
        });
      }
    } else if (isBridge) {
      _exitTimer?.cancel();
      _exitingBridge = false;
    }

    if (notify && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.lyrics;
    if (payload == null ||
        payload.lines.isEmpty ||
        _cue.kind == _CinemaCueKind.none) {
      return const SizedBox.shrink();
    }

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final bridgeAlignment = _alignmentForTextAlign(widget.textAlign);

    if (_cue.kind == _CinemaCueKind.bridge) {
      return _InstrumentalBridgeCard(
        key: const Key('cinema_bridge_indicator'),
        accentColor: widget.accentColor,
        progressListenable: _bridgeProgress,
        alignment: bridgeAlignment,
        isPlaying: widget.isPlaying,
        exiting: false,
      );
    }

    final lines = payload.lines;
    final activeIdx = _cue.activeIdx.clamp(0, lines.length - 1);
    final activeLine = lines[activeIdx];
    final nextLine = activeIdx + 1 < lines.length ? lines[activeIdx + 1] : null;
    final lineEnd =
        activeLine.end ??
        nextLine?.start ??
        (widget.trackDuration > activeLine.start
            ? widget.trackDuration
            : activeLine.start + const Duration(seconds: 4));
    final isGolden = widget.goldenLineIndex == activeIdx;
    final ghostLine = nextLine ?? (activeIdx > 0 ? lines[activeIdx - 1] : null);
    final align = _crossAxisForTextAlign(widget.textAlign);

    final displayStyle = editorialDisplayStyle(
      fontSize: widget.fontSize,
      fontWeight: FontWeight.w700,
      fontStyle: widget.moodSpec.italicSerif
          ? FontStyle.italic
          : FontStyle.normal,
      color: const Color(0xFFF6F6F9),
      height: 1.16,
      shadows: const [
        Shadow(color: Color(0x99000000), offset: Offset(0, 1.5), blurRadius: 6),
      ],
    );

    final formatted = CinemaLyricStage.formatDisplayPhrase(
      activeLine.text,
      lowercase: widget.moodSpec.quietLowercase,
    );

    final phraseWidget = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress:
          (widget.onToggleGoldenLine == null &&
              widget.onCreateLyricPosterCard == null)
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onToggleGoldenLine?.call(activeIdx);
              widget.onCreateLyricPosterCard?.call(activeIdx);
            },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align,
        children: [
          AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : Duration(milliseconds: widget.moodSpec.entranceDurationMs),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              if (disableAnimations) return child;
              final slide = Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(animation);
              final scale = Tween<double>(
                begin: 0.96,
                end: widget.moodSpec.scalePunch,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: slide,
                  child: ScaleTransition(scale: scale, child: child),
                ),
              );
            },
            child: _ActiveEditorialPhrase(
              key: ValueKey('cinema_phrase_$activeIdx'),
              activeLine: activeLine,
              lineEnd: lineEnd,
              formatted: formatted,
              displayStyle: displayStyle,
              textAlign: widget.textAlign,
              align: align,
              accentColor: widget.accentColor,
              moodSpec: widget.moodSpec,
              isGolden: isGolden,
              disableAnimations: disableAnimations,
              positionListenable: widget.positionListenable,
              seekPreviewListenable: widget.seekPreviewListenable,
              lyricOffset: widget.lyricOffset,
            ),
          ),
          if (ghostLine != null && ghostLine.text.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              widget.moodSpec.quietLowercase
                  ? ghostLine.text.toLowerCase()
                  : ghostLine.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: widget.textAlign,
              style: editorialDisplayStyle(
                fontSize: (widget.fontSize * 0.62).clamp(13.0, 20.0),
                fontWeight: FontWeight.w500,
                fontStyle: widget.moodSpec.italicSerif
                    ? FontStyle.italic
                    : FontStyle.normal,
                color: const Color(0xFFF6F6F9).withValues(alpha: 0.30),
                height: 1.25,
              ),
            ),
          ],
        ],
      ),
    );

    if (!_exitingBridge) return phraseWidget;
    return Stack(
      alignment: Alignment.center,
      children: [
        phraseWidget,
        _InstrumentalBridgeCard(
          key: const Key('cinema_bridge_indicator'),
          accentColor: widget.accentColor,
          progressListenable: _bridgeProgress,
          alignment: bridgeAlignment,
          isPlaying: widget.isPlaying,
          exiting: true,
        ),
      ],
    );
  }

  static Alignment _alignmentForTextAlign(TextAlign align) {
    return switch (align) {
      TextAlign.right => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => Alignment.centerLeft,
    };
  }

  static CrossAxisAlignment _crossAxisForTextAlign(TextAlign align) {
    return switch (align) {
      TextAlign.right => CrossAxisAlignment.end,
      TextAlign.center => CrossAxisAlignment.center,
      _ => CrossAxisAlignment.start,
    };
  }
}

class _ActiveEditorialPhrase extends StatelessWidget {
  const _ActiveEditorialPhrase({
    required this.activeLine,
    required this.lineEnd,
    required this.formatted,
    required this.displayStyle,
    required this.textAlign,
    required this.align,
    required this.accentColor,
    required this.moodSpec,
    required this.isGolden,
    required this.disableAnimations,
    required this.positionListenable,
    required this.seekPreviewListenable,
    required this.lyricOffset,
    super.key,
  });

  final LyricLine activeLine;
  final Duration lineEnd;
  final String formatted;
  final TextStyle displayStyle;
  final TextAlign textAlign;
  final CrossAxisAlignment align;
  final Color accentColor;
  final LyricVideoMoodSpec moodSpec;
  final bool isGolden;
  final bool disableAnimations;
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration?>? seekPreviewListenable;
  final Duration lyricOffset;

  @override
  Widget build(BuildContext context) {
    final listenable = seekPreviewListenable == null
        ? positionListenable
        : Listenable.merge([positionListenable, seekPreviewListenable!]);
    final phraseContent = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        activeLine.words.isNotEmpty
            ? _WordSweptEditorialPhrase(
                words: activeLine.words,
                positionListenable: positionListenable,
                seekPreviewListenable: seekPreviewListenable,
                lyricOffset: lyricOffset,
                repaintListenable: listenable,
                style: displayStyle,
                textAlign: textAlign,
                accentColor: accentColor,
                lowercase: moodSpec.quietLowercase,
              )
            : Text(formatted, textAlign: textAlign, style: displayStyle),
        if (isGolden)
          Container(
            key: const Key('cinema_golden_underline'),
            margin: const EdgeInsets.only(top: 6),
            width: 96,
            height: 1.5,
            decoration: BoxDecoration(
              color: CinemaLyricStage._goldenUnderlineColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );

    if (disableAnimations) {
      return phraseContent;
    }

    return AnimatedBuilder(
      animation: listenable,
      child: phraseContent,
      builder: (context, child) {
        final rawPos = seekPreviewListenable?.value ?? positionListenable.value;
        final pos = rawPos + lyricOffset;
        final phraseTotalMs = math.max(
          1,
          (lineEnd - activeLine.start).inMilliseconds,
        );
        final phraseProgress =
            ((pos - activeLine.start).inMilliseconds / phraseTotalMs).clamp(
              0.0,
              1.0,
            );
        final driftX =
            (phraseProgress - 0.5) *
            moodSpec.microDriftPx *
            (textAlign == TextAlign.right ? -1.0 : 1.0);
        return Transform.translate(offset: Offset(driftX, 0), child: child);
      },
    );
  }
}

class _InstrumentalBridgeCard extends StatefulWidget {
  const _InstrumentalBridgeCard({
    required this.accentColor,
    required this.progressListenable,
    required this.alignment,
    required this.isPlaying,
    required this.exiting,
    super.key,
  });

  final Color accentColor;
  final ValueListenable<double> progressListenable;
  final Alignment alignment;
  final bool isPlaying;
  final bool exiting;

  @override
  State<_InstrumentalBridgeCard> createState() =>
      _InstrumentalBridgeCardState();
}

class _InstrumentalBridgeCardState extends State<_InstrumentalBridgeCard>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _exitController;
  late final Animation<double> _exitScale;
  late final Animation<double> _exitOpacity;
  Timer? _entryDelayTimer;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _exitScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.2,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.2,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 65,
      ),
    ]).animate(_exitController);
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitController,
        curve: const Interval(0.625, 1.0, curve: Curves.easeOut),
      ),
    );

    if (widget.exiting) {
      _entryController.value = 1.0;
      unawaited(_exitController.forward());
    } else {
      _entryDelayTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted) unawaited(_entryController.forward());
      });
    }
  }

  @override
  void didUpdateWidget(covariant _InstrumentalBridgeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.exiting && widget.exiting) {
      _entryDelayTimer?.cancel();
      _entryController.value = 1.0;
      unawaited(_exitController.forward(from: 0.0));
    }
  }

  @override
  void dispose() {
    _entryDelayTimer?.cancel();
    _entryController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final pill = Container(
      key: const Key('cinema_bridge_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x330B0D12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MorphingSquircleIndicator(
            size: 28,
            color: widget.accentColor,
            isPlaying: widget.isPlaying,
            progressListenable: widget.progressListenable,
          ),
          const SizedBox(width: 10),
          Text(
            'Music',
            style: editorialDisplayStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              fontStyle: FontStyle.italic,
              color: widget.accentColor.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );

    if (disableAnimations) {
      return Align(alignment: widget.alignment, child: pill);
    }

    return Align(
      alignment: widget.alignment,
      child: AnimatedBuilder(
        animation: Listenable.merge([_entryController, _exitController]),
        builder: (context, child) {
          final opacity = widget.exiting
              ? _exitOpacity.value
              : _entryController.value;
          final scale = widget.exiting ? _exitScale.value : 1.0;
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: pill,
      ),
    );
  }
}

class _WordSweptEditorialPhrase extends StatefulWidget {
  const _WordSweptEditorialPhrase({
    required this.words,
    required this.positionListenable,
    required this.seekPreviewListenable,
    required this.lyricOffset,
    required this.repaintListenable,
    required this.style,
    required this.textAlign,
    required this.accentColor,
    required this.lowercase,
  });

  final List<LyricWord> words;
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration?>? seekPreviewListenable;
  final Duration lyricOffset;
  final Listenable repaintListenable;
  final TextStyle style;
  final TextAlign textAlign;
  final Color accentColor;
  final bool lowercase;

  @override
  State<_WordSweptEditorialPhrase> createState() =>
      _WordSweptEditorialPhraseState();
}

class _WordSweptEditorialPhraseState extends State<_WordSweptEditorialPhrase> {
  TextPainter? _cachedPainter;
  List<({int startMs, int endMs, int textStart, int textEnd})> _wordRanges =
      const [];
  double? _cachedWidth;
  List<LyricWord>? _cachedWords;
  TextStyle? _cachedStyle;
  TextAlign? _cachedAlign;
  bool? _cachedLowercase;

  void _ensureLayout(double maxWidth) {
    if (_cachedPainter != null &&
        _cachedWidth == maxWidth &&
        identical(_cachedWords, widget.words) &&
        _cachedStyle == widget.style &&
        _cachedAlign == widget.textAlign &&
        _cachedLowercase == widget.lowercase) {
      return;
    }
    final buffer = StringBuffer();
    final ranges = <({int startMs, int endMs, int textStart, int textEnd})>[];
    for (var i = 0; i < widget.words.length; i++) {
      final word = widget.words[i];
      final raw = widget.lowercase ? word.text.toLowerCase() : word.text;
      final start = buffer.length;
      buffer.write(raw);
      final end = buffer.length;
      ranges.add((
        startMs: word.start.inMilliseconds,
        endMs: word.end.inMilliseconds,
        textStart: start,
        textEnd: end,
      ));
      if (i + 1 < widget.words.length && !word.text.endsWith(' ')) {
        buffer.write(' ');
      }
    }

    final painter = TextPainter(
      text: TextSpan(
        text: buffer.toString(),
        style: widget.style.copyWith(color: const Color(0xFFF6F6F9)),
      ),
      textAlign: widget.textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);

    _cachedPainter = painter;
    _wordRanges = ranges;
    _cachedWidth = maxWidth;
    _cachedWords = widget.words;
    _cachedStyle = widget.style;
    _cachedAlign = widget.textAlign;
    _cachedLowercase = widget.lowercase;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 360.0;
        _ensureLayout(maxWidth);
        final size = _cachedPainter!.size;
        return RepaintBoundary(
          child: CustomPaint(
            key: const Key('cinema_word_swept_paint'),
            size: Size(maxWidth, size.height),
            painter: _WordSweptPhrasePainter(
              painter: _cachedPainter!,
              wordRanges: _wordRanges,
              positionListenable: widget.positionListenable,
              seekPreviewListenable: widget.seekPreviewListenable,
              lyricOffset: widget.lyricOffset,
              repaintListenable: widget.repaintListenable,
              accentColor: widget.accentColor,
            ),
          ),
        );
      },
    );
  }
}

class _WordSweptPhrasePainter extends CustomPainter {
  _WordSweptPhrasePainter({
    required this.painter,
    required this.wordRanges,
    required this.positionListenable,
    required this.seekPreviewListenable,
    required this.lyricOffset,
    required Listenable repaintListenable,
    required this.accentColor,
  }) : super(repaint: repaintListenable);

  final TextPainter painter;
  final List<({int startMs, int endMs, int textStart, int textEnd})> wordRanges;
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration?>? seekPreviewListenable;
  final Duration lyricOffset;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rawPos = seekPreviewListenable?.value ?? positionListenable.value;
    final posMs = (rawPos + lyricOffset).inMilliseconds;

    // Base dim text pass
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = const Color(0x61FFFFFF),
    );
    painter.paint(canvas, Offset.zero);
    canvas.restore();

    // Lit word boxes clipped cleanly to word progress
    for (final range in wordRanges) {
      final dur = math.max(1, range.endMs - range.startMs);
      final p = ((posMs - range.startMs) / dur).clamp(0.0, 1.0);
      if (p <= 0.0) continue;

      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: range.textStart, extentOffset: range.textEnd),
      );
      for (final box in boxes) {
        final rect = box.toRect().inflate(1.5);
        final litRect = Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width * p,
          rect.height,
        );
        canvas.save();
        canvas.clipRect(litRect);
        painter.paint(canvas, Offset.zero);
        if (p < 1.0) {
          canvas.drawRect(
            Rect.fromLTWH(
              math.max(rect.left, litRect.right - 6),
              rect.top,
              6,
              rect.height,
            ),
            Paint()
              ..color = accentColor.withValues(alpha: 0.45)
              ..blendMode = BlendMode.srcATop,
          );
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WordSweptPhrasePainter oldDelegate) =>
      oldDelegate.painter != painter ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.lyricOffset != lyricOffset;
}
