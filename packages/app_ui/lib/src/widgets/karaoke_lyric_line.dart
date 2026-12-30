import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Renders a single lyric line with:
/// - Smooth word-by-word karaoke sweep (`LinearGradient` shader on `Paint()`)
///   when [line.words] is populated, preserving spaces and lifting the active word.
/// - [activeWrapper] (e.g. `KaraokeSquircle`) fallback for line-synced tracks.
/// - Depth scaling (`1.04` active vs `0.95` inactive at `0.36` opacity).
/// - Optional aligned romanization / translation sub-line underneath.
class KaraokeLyricLine extends StatelessWidget {
  const KaraokeLyricLine({
    required this.line,
    required this.isActive,
    required this.positionListenable,
    required this.fontSize,
    required this.displayMode,
    this.hasMultipleWords = true,
    this.onTap,
    this.activeWrapper,
    super.key,
  });

  final LyricLine line;
  final bool isActive;
  final ValueListenable<Duration> positionListenable;
  final double fontSize;
  final LyricsDisplayMode displayMode;
  final bool hasMultipleWords;
  final VoidCallback? onTap;
  final Widget Function(Widget child)? activeWrapper;

  static final RegExp _rtlScript = RegExp(
    r'[\u0590-\u05FF\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]',
  );

  @visibleForTesting
  static int get debugLayoutCount => _WordGradientPainter._layoutCount;

  @visibleForTesting
  static void debugResetLayoutCache() {
    _WordGradientPainter.resetCache();
  }

  String _primaryText() {
    switch (displayMode) {
      case LyricsDisplayMode.original:
      case LyricsDisplayMode.withSupplements:
        return line.text;
      case LyricsDisplayMode.romanized:
        return (line.romanized?.isNotEmpty ?? false)
            ? line.romanized!
            : line.text;
      case LyricsDisplayMode.translated:
        return (line.translated?.isNotEmpty ?? false)
            ? line.translated!
            : line.text;
    }
  }

  String? _secondaryText() {
    if (displayMode == LyricsDisplayMode.original) return null;
    if (displayMode == LyricsDisplayMode.withSupplements) {
      final parts = <String>[
        if (line.romanized?.isNotEmpty ?? false) line.romanized!,
        if (line.translated?.isNotEmpty ?? false) line.translated!,
      ];
      return parts.isEmpty ? null : parts.join(' • ');
    }
    // In romanized/translated primary mode, show original subtle reference.
    final primary = _primaryText();
    return primary == line.text ? null : line.text;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final primaryText = _primaryText();
    final secondaryText = _secondaryText();
    final isRtl = _rtlScript.hasMatch(primaryText);
    final direction = isRtl ? TextDirection.rtl : TextDirection.ltr;
    final align = isRtl ? TextAlign.right : TextAlign.left;
    final showWordSync =
        isActive &&
        line.words.isNotEmpty &&
        displayMode != LyricsDisplayMode.romanized &&
        displayMode != LyricsDisplayMode.translated;

    Widget content;
    if (showWordSync) {
      content = RepaintBoundary(
        child: Wrap(
          spacing: 0,
          runSpacing: 2,
          children: [
            for (var i = 0; i < line.words.length; i++)
              _WordSweepSpan(
                word: line.words[i],
                displayText:
                    (i < line.words.length - 1 &&
                        !line.words[i].text.endsWith(' '))
                    ? '${line.words[i].text} '
                    : line.words[i].text,
                positionListenable: positionListenable,
                fontSize: fontSize,
                brightColor: colors.foreground,
                accentColor: colors.primary,
              ),
          ],
        ),
      );
    } else {
      content = Text(
        primaryText,
        textDirection: direction,
        textAlign: align,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
          height: 1.32,
          color: isActive
              ? colors.foreground
              : colors.foreground.withValues(alpha: 0.36),
        ),
      );
    }

    final column = Column(
      crossAxisAlignment: isRtl
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        content,
        if (secondaryText != null && secondaryText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            secondaryText,
            textDirection: direction,
            textAlign: align,
            style: TextStyle(
              fontSize: fontSize * 0.62,
              fontWeight: FontWeight.w500,
              color: colors.foreground.withValues(
                alpha: isActive ? 0.68 : 0.30,
              ),
            ),
          ),
        ],
      ],
    );

    final wrapped = (isActive && activeWrapper != null)
        ? activeWrapper!(column)
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: column,
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedScale(
        scale: isActive ? 1.04 : 0.95,
        alignment: Alignment.centerLeft,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: wrapped,
      ),
    );
  }
}

class _WordSweepSpan extends StatelessWidget {
  const _WordSweepSpan({
    required this.word,
    required this.displayText,
    required this.positionListenable,
    required this.fontSize,
    required this.brightColor,
    required this.accentColor,
  });

  final LyricWord word;
  final String displayText;
  final ValueListenable<Duration> positionListenable;
  final double fontSize;
  final Color brightColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WordGradientPainter(
        text: displayText,
        word: word,
        positionListenable: positionListenable,
        fontSize: fontSize,
        brightColor: brightColor,
        accentColor: accentColor,
        mutedColor: brightColor.withValues(alpha: 0.36),
      ),
      child: Text(
        displayText,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.32,
          // Transparent placeholder sizes layout identically to CustomPaint.
          color: const Color(0x00000000),
        ),
      ),
    );
  }
}

class _WordGradientPainter extends CustomPainter {
  _WordGradientPainter({
    required this.text,
    required this.word,
    required this.positionListenable,
    required this.fontSize,
    required this.brightColor,
    required this.accentColor,
    required this.mutedColor,
  }) : super(repaint: positionListenable);

  final String text;
  final LyricWord word;
  final ValueListenable<Duration> positionListenable;
  final double fontSize;
  final Color brightColor;
  final Color accentColor;
  final Color mutedColor;

  static const int _maxCacheEntries = 512;
  static final Map<String, TextPainter> _painterCache = <String, TextPainter>{};
  static int _layoutCount = 0;

  static void resetCache() {
    for (final p in _painterCache.values) {
      p.dispose();
    }
    _painterCache.clear();
    _layoutCount = 0;
  }

  static TextPainter _cachedPainter(String text, double fontSize, Color color) {
    final key =
        '$text\u0000${fontSize.toStringAsFixed(2)}\u0000${color.toARGB32()}';
    final existing = _painterCache.remove(key);
    if (existing != null) {
      _painterCache[key] = existing;
      return existing;
    }
    if (_painterCache.length >= _maxCacheEntries) {
      final oldestKey = _painterCache.keys.first;
      _painterCache.remove(oldestKey)?.dispose();
    }
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.32,
          color: color,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    _layoutCount++;
    _painterCache[key] = painter;
    return painter;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final startMs = word.start.inMilliseconds;
    final endMs = math.max(startMs + 1, word.end.inMilliseconds);
    final posMs = positionListenable.value.inMilliseconds;
    final progress = ((posMs - startMs) / (endMs - startMs)).clamp(0.0, 1.0);
    final isCurrentlySweeping = progress > 0.0 && progress < 1.0;

    if (progress <= 0.0) {
      _cachedPainter(text, fontSize, mutedColor).paint(canvas, Offset.zero);
      return;
    }
    if (progress >= 1.0) {
      _cachedPainter(text, fontSize, brightColor).paint(canvas, Offset.zero);
      return;
    }

    final splitX = size.width * progress;
    canvas.save();
    if (isCurrentlySweeping) {
      canvas.translate(0, -1.5);
    }

    // Paint muted right-hand portion using cached TextPainter.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(splitX, -2, size.width, size.height + 4));
    _cachedPainter(text, fontSize, mutedColor).paint(canvas, Offset.zero);
    canvas.restore();

    // Paint active left-hand portion using cached TextPainter.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, -2, splitX, size.height + 4));
    _cachedPainter(text, fontSize, accentColor).paint(canvas, Offset.zero);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WordGradientPainter oldDelegate) =>
      oldDelegate.word != word ||
      oldDelegate.text != text ||
      oldDelegate.fontSize != fontSize ||
      oldDelegate.brightColor != brightColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.mutedColor != mutedColor;
}
