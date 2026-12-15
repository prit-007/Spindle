import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Client for the LRCLIB lyrics service.
///
/// Uses `/api/get` (artist + title + duration, `±2 s`) first, then falls back
/// to `/api/v2/search`. Returns `null` on a miss so the caller can record a
/// negative cache entry.
class LrclibClient {
  /// Creates a client. [client] is injected for testing; [baseUrl] defaults to
  /// the public LRCLIB endpoint.
  LrclibClient({http.Client? client, String baseUrl = 'https://lrclib.net'}) {
    _client = client ?? IOClient();
    _baseUrl = baseUrl;
  }

  late http.Client _client;
  late String _baseUrl;

  /// Normalizes a title/artist before lookup: strips website domains,
  /// parenthetical/bracketed junk (`(...)`, `[...]`, `{...}`), file extensions,
  /// `feat.` credits, trailing dash suffixes, and lowercases.
  static String normalize(String value) {
    var v = MetadataCleaner.clean(value);
    v = v.replaceAll(
      RegExp(r'\s*(?:feat\.?|ft\.?|featuring)\s+.*', caseSensitive: false),
      '',
    );
    return v.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  }

  /// Fetches lyrics for [track], returning `null` when none are found.
  Future<LyricsPayload?> fetch(Track track) async {
    final artist = normalize(track.artist);
    final title = normalize(
      track.title.replaceFirst(RegExp(r'^\d{1,3}[\s._-]+'), ''),
    );
    if (title.isEmpty) {
      return null;
    }

    if (artist.isNotEmpty && artist != 'unknown artist') {
      if (track.duration > Duration.zero) {
        final payload = await _get(artist, title, track.duration.inSeconds);
        if (payload != null) {
          return payload;
        }
      }
      final v2 = await _search('/api/v2/search', {
        'artist_name': artist,
        'track_name': title,
      });
      if (v2 != null) {
        return v2;
      }
      final v1 = await _search('/api/search', {
        'artist_name': artist,
        'track_name': title,
      });
      if (v1 != null) {
        return v1;
      }
    }

    return _search('/api/search', {'q': title});
  }

  /// Searches LRCLIB directly using a user-provided [title] and optional [artist].
  Future<LyricsPayload?> searchCustom(String title, {String? artist}) async {
    final cleanTitle = normalize(title);
    if (cleanTitle.isEmpty) return null;
    final cleanArtist = artist == null ? '' : normalize(artist);
    if (cleanArtist.isNotEmpty) {
      final v2 = await _search('/api/v2/search', {
        'artist_name': cleanArtist,
        'track_name': cleanTitle,
      });
      if (v2 != null) return v2;
    }
    return _search('/api/search', {'q': '$cleanArtist $cleanTitle'.trim()});
  }

  Future<LyricsPayload?> _get(String artist, String title, int duration) async {
    final url = Uri.parse(_baseUrl).replace(
      path: '/api/get',
      queryParameters: {
        'artist_name': artist,
        'track_name': title,
        'duration': duration.toString(),
      },
    );
    http.Response response;
    try {
      response = await _client.get(url);
    } on Object {
      return null;
    }
    if (response.statusCode != 200) {
      return null;
    }
    return _parseGetResponse(
      _decodeMap(utf8.decode(response.bodyBytes, allowMalformed: true)),
    );
  }

  Future<LyricsPayload?> _search(
    String path,
    Map<String, String> queryParameters,
  ) async {
    final url = Uri.parse(_baseUrl)
        .replace(path: path, queryParameters: queryParameters);
    http.Response response;
    try {
      response = await _client.get(url).timeout(const Duration(seconds: 6));
    } on Object {
      return null;
    }
    if (response.statusCode != 200) {
      return null;
    }
    final list = _decodeList(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (list == null || list.isEmpty) {
      return null;
    }
    return _parseGetResponse(list.first as Map<String, dynamic>?);
  }

  LyricsPayload? _parseGetResponse(Map<String, dynamic>? map) {
    if (map == null) {
      return null;
    }
    if (map['instrumental'] == true) {
      return null;
    }
    final lyrics =
        (map['syncedLyrics'] as String?) ?? (map['lyrics'] as String?);
    final plain = map['plainLyrics'] as String?;
    if (lyrics != null && lyrics.isNotEmpty) {
      final lines = _parseLrc(lyrics);
      return LyricsPayload(
        lines: lines,
        hasWordSync: false,
        plainText: plain,
        source: 'lrclib',
      );
    }
    if (plain != null && plain.isNotEmpty) {
      return LyricsPayload(
        lines: const [],
        hasWordSync: false,
        plainText: plain,
        source: 'lrclib',
      );
    }
    return null;
  }

  static final _tagRegExp = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]');
  static final _stripTagsRegExp = RegExp(r'\[[^\]]*\]');

  List<LyricLine> _parseLrc(String lrc) {
    final entries = <(Duration, String)>[];
    for (final raw in lrc.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        continue;
      }
      final text = line.replaceAll(_stripTagsRegExp, '').trim();
      if (text.isEmpty) {
        continue;
      }
      final matches = _tagRegExp.allMatches(line);
      if (matches.isEmpty) {
        continue;
      }
      for (final match in matches) {
        final minutes = int.tryParse(match.group(1) ?? '0') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '0') ?? 0;
        final frac = match.group(3);
        final fraction = frac == null
            ? 0
            : int.tryParse(frac.padRight(3, '0')) ?? 0;
        final start = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: fraction,
        );
        entries.add((start, text));
      }
    }

    entries.sort((a, b) => a.$1.compareTo(b.$1));

    final lines = <LyricLine>[];
    for (var i = 0; i < entries.length; i++) {
      final end = i + 1 < entries.length ? entries[i + 1].$1 : null;
      lines.add(LyricLine(start: entries[i].$1, end: end, text: entries[i].$2));
    }
    return lines;
  }

  static Map<String, dynamic>? _decodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on Object {
      return null;
    }
    return null;
  }

  static List<dynamic>? _decodeList(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is List<dynamic>) {
        return decoded;
      }
    } on Object {
      return null;
    }
    return null;
  }
}
