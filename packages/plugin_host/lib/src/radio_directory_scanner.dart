import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

import 'radio_browser_plugin.dart';
import 'somafm_plugin.dart';

/// Scans user-supplied radio directory URLs (Radio Browser JSON, SomaFM JSON,
/// `.m3u` / `.m3u8`, or `.pls`) into live [Track] entries.
class RadioDirectoryScanner {
  RadioDirectoryScanner({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;

  Future<List<Track>> scanUrl(Uri directoryUrl) async {
    final response = await _client.get(directoryUrl);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TrackNotFoundException(
        'Custom radio directory failed (${response.statusCode}): $directoryUrl',
      );
    }
    return parseResponse(
      directoryUrl: directoryUrl,
      body: response.body,
      sourceId: 'custom_radio_${directoryUrl.host}',
    );
  }

  /// Parses a fetched directory [body] into live [Track] entries.
  static List<Track> parseResponse({
    required Uri directoryUrl,
    required String body,
    required String sourceId,
  }) {
    final trimmed = body.trimLeft();
    if (directoryUrl.path.toLowerCase().endsWith('.pls') ||
        trimmed.toLowerCase().contains('[playlist]')) {
      return _parsePls(trimmed, sourceId: sourceId);
    }
    if (trimmed.startsWith('[')) {
      return RadioBrowserPlugin.parseStationsJson(trimmed, sourceId: sourceId);
    }
    if (trimmed.startsWith('{')) {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic> && decoded['channels'] is List) {
        return SomaFmPlugin.parseChannelsJson(trimmed, sourceId: sourceId);
      }
    }
    return _parseM3u(trimmed, sourceId: sourceId);
  }

  static List<Track> _parseM3u(String body, {required String sourceId}) {
    final tracks = <Track>[];
    String? pendingTitle;
    for (final rawLine in const LineSplitter().convert(body)) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTINF:')) {
        final comma = line.indexOf(',');
        if (comma >= 0 && comma + 1 < line.length) {
          pendingTitle = line.substring(comma + 1).trim();
        }
        continue;
      }
      if (line.startsWith('#')) continue;
      final uri = Uri.tryParse(line);
      if (uri == null || !uri.hasScheme) continue;
      tracks.add(
        Track(
          id: line,
          sourceId: sourceId,
          title: pendingTitle?.isNotEmpty == true
              ? pendingTitle!
              : (uri.host.isNotEmpty ? uri.host : 'Live Station'),
          artist: uri.host.isNotEmpty ? uri.host : 'Live Radio',
          uri: uri,
          isLiveStream: true,
        ),
      );
      pendingTitle = null;
    }
    return tracks;
  }

  static List<Track> _parsePls(String body, {required String sourceId}) {
    final files = <String, String>{};
    final titles = <String, String>{};
    for (final rawLine in const LineSplitter().convert(body)) {
      final line = rawLine.trim();
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final key = line.substring(0, eq).trim();
      final val = line.substring(eq + 1).trim();
      final lower = key.toLowerCase();
      if (lower.startsWith('file')) {
        files[lower.substring(4)] = val;
      } else if (lower.startsWith('title')) {
        titles[lower.substring(5)] = val;
      }
    }
    final tracks = <Track>[];
    for (final entry in files.entries) {
      final uri = Uri.tryParse(entry.value);
      if (uri == null || !uri.hasScheme) continue;
      final title = titles[entry.key];
      tracks.add(
        Track(
          id: entry.value,
          sourceId: sourceId,
          title: (title != null && title.isNotEmpty)
              ? title
              : (uri.host.isNotEmpty ? uri.host : 'Live Station'),
          artist: uri.host.isNotEmpty ? uri.host : 'Live Radio',
          uri: uri,
          isLiveStream: true,
        ),
      );
    }
    return tracks;
  }
}
