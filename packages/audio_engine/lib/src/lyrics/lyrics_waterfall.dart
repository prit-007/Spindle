import 'dart:developer' as developer;
import 'dart:io';

import 'package:core_domain/core_domain.dart';

import 'lrclib_client.dart';

/// Optional callback that reads embedded lyrics tags (`USLT`/`LYRICS`) from [track].
typedef EmbeddedLyricsReader = Future<String?> Function(Track track);

/// 5-tier lyrics resolver enforcing:
/// 1. SQLite `lyrics_cache` (handled by [PlaybackCoordinator])
/// 2. Embedded audio tags ([embeddedLyricsReader])
/// 3. Adjacent sidecar `.elrc` / `.lrc` files
/// 4. LRCLIB `/api/get` (`±2s`)
/// 5. LRCLIB `/api/v2/search` & `/api/search`
final class LyricsWaterfall {
  LyricsWaterfall({required this._lrclibClient, this.embeddedLyricsReader});

  final LrclibClient _lrclibClient;
  final EmbeddedLyricsReader? embeddedLyricsReader;

  static final _lineTag = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]');
  static final _wordTag = RegExp(r'<(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?>');
  static final _stripLineTags = RegExp(r'\[[^\]]*\]');

  /// Fetches lyrics for [track] using the strict local-first waterfall.
  Future<LyricsPayload?> fetch(Track track) async {
    if (embeddedLyricsReader != null) {
      try {
        final embedded = await embeddedLyricsReader!(track);
        if (embedded != null && embedded.trim().isNotEmpty) {
          return parseContent(embedded, source: 'embedded');
        }
      } on Object catch (error) {
        // Embedded tag read failure is non-fatal: fall through to
        // sidecar/network, but keep the failure visible.
        developer.log(
          'lyrics waterfall: embedded tag read failed for '
          '"${track.id}": $error',
          name: 'audio_engine',
          level: 500, // DEBUG
        );
      }
    }

    final sidecar = await _readSidecar(track);
    if (sidecar != null) {
      return sidecar;
    }

    return _lrclibClient.fetch(track);
  }

  Future<LyricsPayload?> _readSidecar(Track track) async {
    final uri = track.uri;
    if (uri == null || uri.scheme != 'file') {
      return null;
    }
    final audioPath = uri.toFilePath();
    final dot = audioPath.lastIndexOf('.');
    final base = dot < 0 ? audioPath : audioPath.substring(0, dot);

    for (final ext in const ['.elrc', '.lrc']) {
      final candidate = File('$base$ext');
      try {
        if (await candidate.exists()) {
          final content = await candidate.readAsString();
          if (content.trim().isNotEmpty) {
            return parseContent(content, source: 'sidecar');
          }
        }
      } on Object {
        continue;
      }
    }
    return null;
  }

  /// Parses LRC, enhanced ELRC (`<mm:ss.xx>word`), or plain lyrics into a [LyricsPayload].
  static LyricsPayload parseContent(String raw, {required String source}) {
    final parsed = <LyricLine>[];
    var hasWordSync = false;

    for (final rawLine in raw.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }
      final lineMatches = _lineTag.allMatches(line).toList();
      if (lineMatches.isEmpty) {
        continue;
      }
      final body = line.replaceAll(_stripLineTags, '').trim();
      if (body.isEmpty) {
        continue;
      }

      final words = _parseElrcWords(body);
      if (words.isNotEmpty) {
        hasWordSync = true;
      }
      final plainLineText = words.isEmpty
          ? body
          : words.map((w) => w.text).join(' ');

      for (final m in lineMatches) {
        parsed.add(
          LyricLine(
            start: _parseTimestamp(m),
            text: plainLineText,
            words: words,
          ),
        );
      }
    }

    if (parsed.isEmpty) {
      return LyricsPayload(
        lines: const [],
        hasWordSync: false,
        plainText: raw.trim(),
        source: source,
      );
    }

    parsed.sort((a, b) => a.start.compareTo(b.start));
    final withEnds = <LyricLine>[
      for (var i = 0; i < parsed.length; i++)
        LyricLine(
          start: parsed[i].start,
          end: i + 1 < parsed.length ? parsed[i + 1].start : null,
          text: parsed[i].text,
          words: parsed[i].words,
        ),
    ];

    return LyricsPayload(
      lines: withEnds,
      hasWordSync: hasWordSync,
      source: source,
    );
  }

  static List<LyricWord> _parseElrcWords(String body) {
    final matches = _wordTag.allMatches(body).toList();
    if (matches.isEmpty) {
      return const [];
    }
    final words = <LyricWord>[];
    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      final start = _parseTimestamp(m);
      final textEnd = i + 1 < matches.length
          ? matches[i + 1].start
          : body.length;
      final wordText = body.substring(m.end, textEnd).trim();
      if (wordText.isEmpty) {
        continue;
      }
      final end = i + 1 < matches.length
          ? _parseTimestamp(matches[i + 1])
          : start + const Duration(milliseconds: 600);
      words.add(LyricWord(start: start, end: end, text: wordText));
    }
    return words;
  }

  static Duration _parseTimestamp(Match m) {
    final minutes = int.tryParse(m.group(1) ?? '0') ?? 0;
    final seconds = int.tryParse(m.group(2) ?? '0') ?? 0;
    final frac = m.group(3);
    final ms = frac == null
        ? 0
        : int.tryParse(frac.padRight(3, '0').substring(0, 3)) ?? 0;
    return Duration(minutes: minutes, seconds: seconds, milliseconds: ms);
  }
}
