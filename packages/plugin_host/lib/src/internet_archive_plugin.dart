import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';

/// Keyless public-domain & Creative Commons audio [MusicProviderPlugin]
/// backed by Internet Archive (`archive.org`).
class InternetArchivePlugin
    with NoLyricsPluginMixin
    implements MusicProviderPlugin {
  InternetArchivePlugin({AllowlistedHttpClient? httpClient})
    : _http =
          httpClient ??
          AllowlistedHttpClient(allowedDomains: const {'archive.org'});

  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'internet_archive',
    name: 'Internet Archive Audio',
    version: '1.0.0',
    capabilities: {
      PluginCapability.contentResolver,
      PluginCapability.chartProvider,
    },
    allowedDomains: {'archive.org'},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final trimmed = query.trim();
    final q = 'mediatype:(audio) AND ($trimmed)';
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': q,
      'fl[]': 'identifier,title,creator',
      'rows': '$limit',
      'output': 'json',
    });
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw StateError(
        'Internet Archive search failed (${response.statusCode})',
      );
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final resp = decoded['response'] as Map<String, dynamic>?;
    final docs = resp?['docs'] as List<dynamic>? ?? const [];
    return docs.whereType<Map<String, dynamic>>().map(_docToTrack).toList();
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final uri = Uri.https(
      'archive.org',
      '/download/$providerTrackId/${providerTrackId}_vbr.mp3',
    );
    return ResolvedStream(url: uri, quality: preferred);
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    return searchTracks('etree', limit: 20);
  }

  Track _docToTrack(Map<String, dynamic> doc) {
    final id = (doc['identifier'] ?? '').toString();
    final title = (doc['title'] ?? 'Archive Recording').toString();
    final creator = doc['creator'];
    final artist = creator is List
        ? (creator.isNotEmpty ? creator.first.toString() : 'Internet Archive')
        : (creator?.toString() ?? 'Internet Archive');

    return Track(
      id: id,
      sourceId: manifest.id,
      title: title,
      artist: artist,
      artworkUri: Uri.https('archive.org', '/services/img/$id'),
      format: 'mp3',
    );
  }
}
