import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';

/// Keyless public streaming [MusicProviderPlugin] backed by the Audius REST API
/// through an [AllowlistedHttpClient].
class AudiusPlugin with NoLyricsPluginMixin implements MusicProviderPlugin {
  AudiusPlugin({
    AllowlistedHttpClient? httpClient,
    this.appName = 'musicplayer',
  }) : _http =
           httpClient ??
           AllowlistedHttpClient(
             allowedDomains: const {
               'api.audius.co',
               'discoveryprovider.audius.co',
             },
           );

  final AllowlistedHttpClient _http;
  final String appName;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'audius',
    name: 'Audius Streaming',
    version: '1.0.0',
    capabilities: {
      PluginCapability.contentResolver,
      PluginCapability.chartProvider,
    },
    allowedDomains: {'api.audius.co', 'discoveryprovider.audius.co'},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final uri = Uri.https('api.audius.co', '/v1/tracks/search', {
      'query': query,
      'limit': '$limit',
      'app_name': appName,
    });
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw StateError('Audius search failed (${response.statusCode})');
    }
    return _parseTrackList(response.body);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final uri = Uri.https(
      'api.audius.co',
      '/v1/tracks/$providerTrackId/stream',
      {'app_name': appName},
    );
    return ResolvedStream(url: uri, quality: preferred);
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    final uri = Uri.https('api.audius.co', '/v1/tracks/trending', {
      'limit': '25',
      'app_name': appName,
    });
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      return const [];
    }
    return _parseTrackList(response.body);
  }

  List<Track> _parseTrackList(String body) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final data = decoded['data'] as List<dynamic>? ?? const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(_itemToTrack)
        .toList(growable: false);
  }

  Track _itemToTrack(Map<String, dynamic> item) {
    final id = (item['id'] ?? '').toString();
    final title = (item['title'] ?? 'Unknown Title').toString();
    final user = item['user'] as Map<String, dynamic>?;
    final artist = (user?['name'] ?? 'Unknown Artist').toString();
    final durationSec = (item['duration'] as num?)?.toInt() ?? 0;
    final genre = item['genre']?.toString();
    final artwork = item['artwork'] as Map<String, dynamic>?;
    final artUrl =
        (artwork?['480x480'] ?? artwork?['1000x1000'] ?? artwork?['150x150'])
            ?.toString();

    return Track(
      id: id,
      sourceId: manifest.id,
      title: title,
      artist: artist,
      genre: genre,
      duration: Duration(seconds: durationSec),
      artworkUri: artUrl == null ? null : Uri.tryParse(artUrl),
      format: 'mp3',
    );
  }
}
