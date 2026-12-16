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
    version: '1.1.0',
    author: 'Community Open API',
    capabilities: {
      PluginCapability.liveStreamProvider,
      PluginCapability.chartProvider,
      PluginCapability.searchSuggestionProvider,
    },
    allowedDomains: {'all.api.radio-browser.info'},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) =>
      searchWithFilters(query: query, limit: limit);

  /// Queries Radio Browser with optional [genre] tag, [country] code, and
  /// [minBitrate]. Falls back to `/json/stations/topvote` when unfiltered.
  Future<List<Track>> searchWithFilters({
    String? query,
    String? genre,
    String? country,
    int? minBitrate,
    int limit = 25,
  }) async {
    final trimmedQuery = query?.trim() ?? '';
    final trimmedGenre = genre?.trim() ?? '';
    final trimmedCountry = country?.trim() ?? '';
    final isUnfiltered =
        trimmedQuery.isEmpty &&
        trimmedGenre.isEmpty &&
        trimmedCountry.isEmpty &&
        minBitrate == null;

    final path = isUnfiltered
        ? '/json/stations/topvote'
        : '/json/stations/search';
    final params = <String, String>{
      'limit': limit.toString(),
      'hidebroken': 'true',
      if (!isUnfiltered) ...{
        'order': 'votes',
        'reverse': 'true',
        if (trimmedQuery.isNotEmpty) 'name': trimmedQuery,
        if (trimmedGenre.isNotEmpty) 'tag': trimmedGenre,
        if (trimmedCountry.isNotEmpty)
          trimmedCountry.length == 2 ? 'countrycode' : 'country':
              trimmedCountry,
        if (minBitrate != null) 'bitrateMin': minBitrate.toString(),
      },
    };

    final url = Uri.https('all.api.radio-browser.info', path, params);
    final response = await _http.get(url);
    if (response.statusCode != 200) {
      throw TrackNotFoundException(
        'Radio Browser request failed: ${response.statusCode}',
      );
    }
    return parseStationsJson(response.body, sourceId: manifest.id);
  }

  /// Parses a Radio Browser JSON station array into live [Track] entries.
  static List<Track> parseStationsJson(
    String body, {
    required String sourceId,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! List) return const <Track>[];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map((station) {
          final streamUrl =
              station['url_resolved']?.toString() ??
              station['url']?.toString() ??
              '';
          final favicon = station['favicon']?.toString();
          final tags = station['tags']?.toString().trim() ?? '';
          final country = station['country']?.toString().trim() ?? '';
          return Track(
            id: streamUrl,
            sourceId: sourceId,
            title: station['name']?.toString().trim() ?? 'Live Station',
            artist: country.isNotEmpty ? country : 'Live Radio',
            genre: tags.isNotEmpty ? tags : null,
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
    return ResolvedStream(
      url: parsed,
      quality: preferred,
      isLive: true,
      protocol: StreamProtocol.icecast,
    );
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) =>
      searchTracks('', limit: 20);
}
