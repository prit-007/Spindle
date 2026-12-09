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
  });

  /// Line start.
  final Duration start;

  /// Line end, when known.
  final Duration? end;

  /// Full line text.
  final String text;

  /// Word-level timings, when word sync is available.
  final List<LyricWord> words;
}

/// Parsed lyrics for a track.
final class LyricsPayload {
  /// Creates a lyrics payload.
  const LyricsPayload({
    required this.lines,
    this.hasWordSync = false,
    this.plainText,
    this.source,
  });

  /// Timed lines.
  final List<LyricLine> lines;

  /// Whether [lines] carry word-level timings.
  final bool hasWordSync;

  /// Unsynchronized fallback text.
  final String? plainText;

  /// Provider that supplied the lyrics, for diagnostics.
  final String? source;

  /// Whether there is anything to render.
  bool get isEmpty =>
      lines.isEmpty && (plainText == null || plainText!.isEmpty);
}
