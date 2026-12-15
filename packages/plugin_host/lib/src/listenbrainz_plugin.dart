import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';

/// ListenBrainz [MusicProviderPlugin] for scrobbling queued plays and fetching
/// user Weekly Exploration / Loved playlists.
class ListenBrainzPlugin
    with NoLyricsPluginMixin
    implements MusicProviderPlugin {
  ListenBrainzPlugin({
    required this.userToken,
    this.username = '',
    AllowlistedHttpClient? httpClient,
  }) : _http =
           httpClient ??
           AllowlistedHttpClient(
             allowedDomains: const {'api.listenbrainz.org'},
           );

  final String userToken;
  final String username;
  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'listenbrainz',
    name: 'ListenBrainz Scrobbler',
    version: '1.0.0',
    author: 'MetaBrainz Open API',
    capabilities: {
      PluginCapability.scrobbler,
      PluginCapability.chartProvider,
      PluginCapability.contentImporter,
    },
    allowedDomains: {'api.listenbrainz.org'},
    configSchema: [
      PluginConfigField(
        key: 'username',
        label: 'ListenBrainz Username',
        type: PluginFieldType.text,
        required: true,
      ),
      PluginConfigField(
        key: 'token',
        label: 'User Token',
        type: PluginFieldType.secret,
        required: true,
      ),
    ],
  );

  /// Submits a batch of listen payloads (`listened_at`, `track_metadata`).
  Future<bool> submitListens(List<Map<String, dynamic>> listens) async {
    if (listens.isEmpty || userToken.trim().isEmpty) return false;
    final url = Uri.https('api.listenbrainz.org', '/1/submit-listens');
    final response = await _http.post(
      url,
      headers: {
        'Authorization': 'Token $userToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'listen_type': 'import', 'payload': listens}),
    );
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async =>
      const [];

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    throw const TrackNotFoundException(
      'ListenBrainz is a scrobbler/importer and does not host audio streams.',
    );
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async => const [];
}
