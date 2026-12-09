import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'plugin_security.dart';

/// Jellyfin / Emby [MusicProviderPlugin] using `X-Emby-Token` authentication
/// over an [AllowlistedHttpClient].
class JellyfinPlugin implements MusicProviderPlugin {
  JellyfinPlugin({
    required Uri baseUrl,
    required String apiKey,
    this.userId = '',
    AllowlistedHttpClient? httpClient,
  })  : _baseUrl = baseUrl,
        // ignore: prefer_initializing_formals
        _apiKey = apiKey,
        _http = httpClient ??
            AllowlistedHttpClient(allowedDomains: {baseUrl.host}),
        manifest = PluginManifest(
          id: 'jellyfin',
          name: 'Jellyfin / Emby',
          version: '1.0.0',
          author: 'Studio Core',
          capabilities: const {
            PluginCapability.contentResolver,
            PluginCapability.chartProvider,
            PluginCapability.lyricsProvider,
            PluginCapability.contentImporter,
          },
          allowedDomains: {baseUrl.host},
          configSchema: const [
            PluginConfigField(
              key: 'url',
              label: 'Server URL',
              type: PluginFieldType.url,
              required: true,
              hint: 'https://jellyfin.example.com',
            ),
            PluginConfigField(
              key: 'apiKey',
              label: 'API Key',
              type: PluginFieldType.secret,
              required: true,
            ),
            PluginConfigField(
              key: 'userId',
              label: 'User ID (optional)',
              type: PluginFieldType.text,
            ),
          ],
        );

  final Uri _baseUrl;
  final String _apiKey;
  final String userId;
  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest;

  Map<String, String> get _authHeaders => {'X-Emby-Token': _apiKey};

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final endpoint = _baseUrl.replace(
      path: '${_baseUrl.path}/Items',
      queryParameters: {
        'SearchTerm': query,
        'IncludeItemTypes': 'Audio',
        'Recursive': 'true',
        'Limit': limit.toString(),
        if (userId.isNotEmpty) 'UserId': userId,
      },
    );
    final response = await _http.get(endpoint, headers: _authHeaders);
    if (response.statusCode != 200) {
      throw TrackNotFoundException('Jellyfin search failed: ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final items = (decoded['Items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final id = item['Id']?.toString() ?? '';
          final ticks = (item['RunTimeTicks'] as num?)?.toInt() ?? 0;
          final artists = (item['Artists'] as List<dynamic>?) ?? const [];
          return Track(
            id: id,
            sourceId: manifest.id,
            title: item['Name']?.toString() ?? 'Unknown',
            artist: artists.isNotEmpty
                ? artists.first.toString()
                : (item['AlbumArtist']?.toString() ?? 'Unknown'),
            album: item['Album']?.toString(),
            duration: Duration(microseconds: ticks ~/ 10),
            format: item['Container']?.toString().toUpperCase(),
          );
        })
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final url = _baseUrl.replace(
      path: '${_baseUrl.path}/Audio/$providerTrackId/universal',
      queryParameters: {
        if (userId.isNotEmpty) 'UserId': userId,
        'AudioCodec': 'flac,opus,mp3',
      },
    );
    return ResolvedStream(url: url, headers: _authHeaders, quality: preferred);
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) =>
      searchTracks('', limit: 25);
}
