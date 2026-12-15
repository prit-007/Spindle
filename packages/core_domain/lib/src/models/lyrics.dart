/// A single timed lyric word.
final class LyricWord {
  /// Creates a timed word.
  const LyricWord({required this.start, required this.end, required this.text});

  /// Word start.
  final Duration start;

  /// Word end.
  final Duration end;

  /// Word text.
  final String text;
}

/// A single timed lyric line.
final class LyricLine {
  /// Creates a lyric line.
  const LyricLine({
    required this.start,
    this.end,
    required this.text,
    this.words = const [],
    this.romanized,
    this.translated,
  });

  /// Line start.
  final Duration start;

  /// Line end, when known.
  final Duration? end;

  /// Full line text (primary language).
  final String text;

  /// Romanized version of [text] (e.g. Japanese kana → romaji), when available.
  final String? romanized;

  /// Translated version of [text] (e.g. Japanese → English), when available.
  final String? translated;

  /// Word-level timings, when word sync is available.
  final List<LyricWord> words;
}

/// How lyrics are displayed on screen.
enum LyricsDisplayMode {
  /// Show only the primary (original) text.
  original,

  /// Show only the romanized text.
  romanized,

  /// Show only the translated text.
  translated,

  /// Show primary text with romanized/translated supplements below.
  withSupplements,
}

/// Parsed lyrics for a track.
final class LyricsPayload {
  /// Creates a lyrics payload.
  const LyricsPayload({
    required this.lines,
    this.hasWordSync = false,
    this.plainText,
    this.source,
    this.displayMode = LyricsDisplayMode.original,
  });

  /// Timed lines.
  final List<LyricLine> lines;

  /// Whether [lines] carry word-level timings.
  final bool hasWordSync;

  /// Unsynchronized fallback text.
  final String? plainText;

  /// Provider that supplied the lyrics, for diagnostics.
  final String? source;

  /// Current display mode for rendering.
  final LyricsDisplayMode displayMode;

  /// Whether there is anything to render.
  bool get isEmpty =>
      lines.isEmpty && (plainText == null || plainText!.isEmpty);
}
