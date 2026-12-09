import 'dart:convert';

import 'package:core_domain/core_domain.dart';

String lyricsSignature(Track track) {
  final artist = _normalize(track.artist);
  final title = _normalize(track.title);
  return '$artist|$title|${track.duration.inSeconds}';
}

String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

String encodeLyrics(LyricsPayload lyrics) => jsonEncode({
  'hasWordSync': lyrics.hasWordSync,
  'plainText': lyrics.plainText,
  'source': lyrics.source,
  'lines': [
    for (final line in lyrics.lines)
      {
        'startMs': line.start.inMilliseconds,
        'endMs': line.end?.inMilliseconds,
        'text': line.text,
        'words': [
          for (final word in line.words)
            {
              'startMs': word.start.inMilliseconds,
              'endMs': word.end.inMilliseconds,
              'text': word.text,
            },
        ],
      },
  ],
});

LyricsPayload? decodeLyrics(String source) {
  try {
    final map = jsonDecode(source) as Map<String, Object?>;
    final lines = <LyricLine>[];
    for (final rawLine in map['lines'] as List<Object?>? ?? const []) {
      final line = rawLine as Map<String, Object?>;
      final words = <LyricWord>[];
      for (final rawWord in line['words'] as List<Object?>? ?? const []) {
        final word = rawWord as Map<String, Object?>;
        words.add(
          LyricWord(
            start: Duration(milliseconds: word['startMs'] as int),
            end: Duration(milliseconds: word['endMs'] as int),
            text: word['text'] as String,
          ),
        );
      }
      final endMs = line['endMs'] as int?;
      lines.add(
        LyricLine(
          start: Duration(milliseconds: line['startMs'] as int),
          end: endMs == null ? null : Duration(milliseconds: endMs),
          text: line['text'] as String,
          words: words,
        ),
      );
    }
    return LyricsPayload(
      lines: lines,
      hasWordSync: map['hasWordSync'] as bool? ?? false,
      plainText: map['plainText'] as String?,
      source: map['source'] as String?,
    );
  } on Object {
    return null;
  }
}
