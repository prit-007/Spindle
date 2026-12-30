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
class CinemaLyricStage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final payload = lyrics;
    if (payload == null || payload.lines.isEmpty) {
      return const SizedBox.shrink();
    }
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final listenable = seekPreviewListenable == null
        ? positionListenable
        : Listenable.merge([positionListenable, seekPreviewListenable!]);

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final rawPos = seekPreviewListenable?.value ?? positionListenable.value;
        final pos = rawPos + lyricOffset;
        final lines = payload.lines;

        // Intro instrumental bridge check
        final firstLine = lines.first;
        if (firstLine.start > _bridgeThreshold && pos < firstLine.start) {
          final totalMs = firstLine.start.inMilliseconds;
          final progress = totalMs > 0
              ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
              : 0.0;
          return _InstrumentalBridgeCard(
            key: const Key('cinema_bridge_indicator'),
            accentColor: accentColor,
            progress: progress,
            alignment: textAlign == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
          );
        }

        final activeIdx = lines.lastIndexWhere((l) => l.start <= pos);
        if (activeIdx < 0) {
          return const SizedBox.shrink();
        }
        final activeLine = lines[activeIdx];
        final nextLine = activeIdx + 1 < lines.length
            ? lines[activeIdx + 1]
            : null;
        final lineEnd =
            activeLine.end ??
            nextLine?.start ??
            (trackDuration > activeLine.start
                ? trackDuration
                : activeLine.start + const Duration(seconds: 4));

        // Interlude instrumental bridge check
        if (nextLine != null &&
            activeLine.end != null &&
            nextLine.start - activeLine.end! > _bridgeThreshold &&
            pos > activeLine.end! &&
            pos < nextLine.start) {
          final gap = nextLine.start - activeLine.end!;
          final elapsed = pos - activeLine.end!;
          final progress = gap.inMilliseconds > 0
              ? (elapsed.inMilliseconds / gap.inMilliseconds).clamp(0.0, 1.0)
              : 0.0;
          return _InstrumentalBridgeCard(
            key: const Key('cinema_bridge_indicator'),
            accentColor: accentColor,
            progress: progress,
            alignment: textAlign == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
          );
        }

        // Outro instrumental bridge check
        if (nextLine == null &&
            trackDuration > lineEnd + _bridgeThreshold &&
            pos > lineEnd) {
          final gap = trackDuration - lineEnd;
          final elapsed = pos - lineEnd;
          final progress = gap.inMilliseconds > 0
              ? (elapsed.inMilliseconds / gap.inMilliseconds).clamp(0.0, 1.0)
              : 0.0;
          return _InstrumentalBridgeCard(
            key: const Key('cinema_bridge_indicator'),
            accentColor: accentColor,
            progress: progress,
            alignment: textAlign == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
          );
        }

        final phraseTotalMs = math.max(
          1,
          (lineEnd - activeLine.start).inMilliseconds,
        );
        final phraseProgress =
            ((pos - activeLine.start).inMilliseconds / phraseTotalMs).clamp(
              0.0,
              1.0,
            );
        final driftX = disableAnimations
            ? 0.0
            : (phraseProgress - 0.5) *
                  moodSpec.microDriftPx *
                  (textAlign == TextAlign.right ? -1.0 : 1.0);

        final isGolden = goldenLineIndex == activeIdx;
        final ghostLine =
            nextLine ?? (activeIdx > 0 ? lines[activeIdx - 1] : null);
        final align = textAlign == TextAlign.right
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start;

        final displayStyle = editorialDisplayStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          fontStyle: moodSpec.italicSerif ? FontStyle.italic : FontStyle.normal,
          color: const Color(0xFFF6F6F9),
          height: 1.16,
          shadows: const [
            Shadow(
              color: Color(0x99000000),
              offset: Offset(0, 1.5),
              blurRadius: 6,
            ),
          ],
        );

        final formatted = formatDisplayPhrase(
          activeLine.text,
          lowercase: moodSpec.quietLowercase,
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress:
              (onToggleGoldenLine == null && onCreateLyricPosterCard == null)
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onToggleGoldenLine?.call(activeIdx);
                  onCreateLyricPosterCard?.call(activeIdx);
                },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: align,
            children: [
              AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : Duration(milliseconds: moodSpec.entranceDurationMs),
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
                    end: moodSpec.scalePunch,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: slide,
                      child: ScaleTransition(scale: scale, child: child),
                    ),
                  );
                },
                child: Transform.translate(
                  key: ValueKey('cinema_phrase_$activeIdx'),
                  offset: Offset(driftX, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: align,
                    children: [
                      activeLine.words.isNotEmpty
                          ? _WordSweptEditorialPhrase(
                              words: activeLine.words,
                              position: pos,
                              style: displayStyle,
                              textAlign: textAlign,
                              accentColor: accentColor,
                              lowercase: moodSpec.quietLowercase,
                            )
                          : Text(
                              formatted,
                              textAlign: textAlign,
                              style: displayStyle,
                            ),
                      if (isGolden)
                        Container(
                          key: const Key('cinema_golden_underline'),
                          margin: const EdgeInsets.only(top: 6),
                          width: 96,
                          height: 1.5,
                          decoration: BoxDecoration(
                            color: _goldenUnderlineColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (ghostLine != null && ghostLine.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  moodSpec.quietLowercase
                      ? ghostLine.text.toLowerCase()
                      : ghostLine.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: textAlign,
                  style: editorialDisplayStyle(
                    fontSize: (fontSize * 0.62).clamp(13.0, 20.0),
                    fontWeight: FontWeight.w500,
                    fontStyle: moodSpec.italicSerif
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
      },
    );
  }
}

class _InstrumentalBridgeCard extends StatelessWidget {
  const _InstrumentalBridgeCard({
    required this.accentColor,
    required this.progress,
    required this.alignment,
    super.key,
  });

  final Color accentColor;
  final double progress;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: MorphingSquircleIndicator(
        size: 34,
        color: accentColor,
        progress: progress,
      ),
    );
  }
}

class _WordSweptEditorialPhrase extends StatelessWidget {
  const _WordSweptEditorialPhrase({
    required this.words,
    required this.position,
    required this.style,
    required this.textAlign,
    required this.accentColor,
    required this.lowercase,
  });

  final List<LyricWord> words;
  final Duration position;
  final TextStyle style;
  final TextAlign textAlign;
  final Color accentColor;
  final bool lowercase;

  @override
  Widget build(BuildContext context) {
    final posMs = position.inMilliseconds;
    return Text.rich(
      textAlign: textAlign,
      TextSpan(
        children: [
          for (var i = 0; i < words.length; i++) ...[
            _buildWordSpan(words[i], posMs),
            if (i + 1 < words.length && !words[i].text.endsWith(' '))
              TextSpan(text: ' ', style: style),
          ],
        ],
      ),
    );
  }

  TextSpan _buildWordSpan(LyricWord word, int posMs) {
    final wordText = lowercase ? word.text.toLowerCase() : word.text;
    final startMs = word.start.inMilliseconds;
    final endMs = word.end.inMilliseconds;
    final dur = math.max(1, endMs - startMs);
    final p = ((posMs - startMs) / dur).clamp(0.0, 1.0);
    if (p <= 0.0) {
      return TextSpan(
        text: wordText,
        style: style.copyWith(
          color: const Color(0xFFF6F6F9).withValues(alpha: 0.38),
        ),
      );
    }
    if (p >= 1.0) {
      return TextSpan(
        text: wordText,
        style: style.copyWith(color: const Color(0xFFF6F6F9)),
      );
    }
    return TextSpan(
      text: wordText,
      style: style.copyWith(
        foreground: Paint()
          ..shader = LinearGradient(
            stops: [0.0, p, math.min(1.0, p + 0.06), 1.0],
            colors: [
              const Color(0xFFF6F6F9),
              accentColor,
              const Color(0xFFF6F6F9).withValues(alpha: 0.38),
              const Color(0xFFF6F6F9).withValues(alpha: 0.38),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 180, 40)),
      ),
    );
  }
}
