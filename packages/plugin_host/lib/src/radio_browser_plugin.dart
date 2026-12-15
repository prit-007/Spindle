import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';

/// Community Radio Browser live radio directory [MusicProviderPlugin].
class RadioBrowserPlugin
    with NoLyricsPluginMixin
    implements MusicProviderPlugin {
  RadioBrowserPlugin({AllowlistedHttpClient? httpClient})
    : _http =
          httpClient ??
          AllowlistedHttpClient(
            allowedDomains: const {'all.api.radio-browser.info'},
          );

  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'radio_browser',
    name: 'Radio Browser & Live FM',
    version: '1.0.0',
    author: 'Community Open API',
    capabilities: {
      PluginCapability.liveStreamProvider,
      PluginCapability.chartProvider,
      PluginCapability.searchSuggestionProvider,
    },
    allowedDomains: {'all.api.radio-browser.info'},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final url = Uri.https(
      'all.api.radio-browser.info',
      '/json/stations/search',
      {
        'name': query,
        'limit': limit.toString(),
        'hidebroken': 'true',
        'order': 'votes',
        'reverse': 'true',
      },
    );
    final response = await _http.get(url);
    if (response.statusCode != 200) {
      throw TrackNotFoundException(
        'Radio Browser request failed: ${response.statusCode}',
      );
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map((station) {
          final streamUrl =
              station['url_resolved']?.toString() ??
              station['url']?.toString() ??
              '';
          final favicon = station['favicon']?.toString();
          return Track(
            id: streamUrl,
            sourceId: manifest.id,
            title: station['name']?.toString().trim() ?? 'Live Station',
            artist: station['tags']?.toString().isNotEmpty == true
                ? station['tags'].toString()
                : (station['country']?.toString() ?? 'Live Radio'),
            format: station['codec']?.toString().toUpperCase(),
            bitrate: (station['bitrate'] as num?)?.toInt(),
            uri: Uri.tryParse(streamUrl),
            artworkUri: (favicon != null && favicon.isNotEmpty)
                ? Uri.tryParse(favicon)
                : null,
            isLiveStream: true,
          );
        })
        .where((t) => t.uri != null)
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final parsed = Uri.tryParse(providerTrackId);
    if (parsed == null) {
      throw const TrackNotFoundException('Invalid live radio stream URL');
    }
    return ResolvedStream(url: parsed, quality: preferred);
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) =>
      searchTracks('', limit: 20);
}
