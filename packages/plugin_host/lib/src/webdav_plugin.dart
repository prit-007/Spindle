import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'plugin_security.dart';

/// WebDAV / Nextcloud Music [MusicProviderPlugin] using HTTP Basic auth and
/// `Range`-seekable stream URLs.
class WebDavPlugin implements MusicProviderPlugin {
  WebDavPlugin({
    required Uri baseUrl,
    required String username,
    required String password,
    AllowlistedHttpClient? httpClient,
  })  : _baseUrl = baseUrl,
        _authHeader =
            'Basic ${base64Encode(utf8.encode('$username:$password'))}',
        _http = httpClient ??
            AllowlistedHttpClient(allowedDomains: {baseUrl.host}),
        manifest = PluginManifest(
          id: 'webdav',
          name: 'WebDAV / Nextcloud',
          version: '1.0.0',
          author: 'Studio Core',
          capabilities: const {
            PluginCapability.contentResolver,
            PluginCapability.contentImporter,
          },
          allowedDomains: {baseUrl.host},
          configSchema: const [
            PluginConfigField(
              key: 'url',
              label: 'WebDAV Root URL',
              type: PluginFieldType.url,
              required: true,
              hint: 'https://cloud.example.com/remote.php/dav/files/user/Music',
            ),
            PluginConfigField(
              key: 'username',
              label: 'Username',
              type: PluginFieldType.text,
              required: true,
            ),
            PluginConfigField(
              key: 'password',
              label: 'App Password',
              type: PluginFieldType.secret,
              required: true,
            ),
          ],
        );

  final Uri _baseUrl;
  final String _authHeader;
  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest;

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final indexUri = _baseUrl.replace(
      path: _baseUrl.path.endsWith('/')
          ? '${_baseUrl.path}index.json'
          : '${_baseUrl.path}/index.json',
    );
    final response = await _http.get(
      indexUri,
      headers: {'Authorization': _authHeader},
    );
    if (response.statusCode != 200) {
      return const [];
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic>) return const [];
    final q = query.trim().toLowerCase();
    return decoded
        .whereType<Map<String, dynamic>>()
        .map((row) => Track(
              id: row['path']?.toString() ?? row['id']?.toString() ?? '',
              sourceId: manifest.id,
              title: row['title']?.toString() ?? 'Unknown',
              artist: row['artist']?.toString() ?? 'WebDAV',
              album: row['album']?.toString(),
              format: row['format']?.toString(),
              duration: Duration(
                seconds: (row['durationSeconds'] as num?)?.toInt() ?? 0,
              ),
            ))
        .where(
          (t) =>
              q.isEmpty ||
              t.title.toLowerCase().contains(q) ||
              t.artist.toLowerCase().contains(q),
        )
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final cleanPath =
        providerTrackId.startsWith('/') ? providerTrackId.substring(1) : providerTrackId;
    final streamUrl = _baseUrl.replace(
      path: _baseUrl.path.endsWith('/')
          ? '${_baseUrl.path}$cleanPath'
          : '${_baseUrl.path}/$cleanPath',
    );
    return ResolvedStream(
      url: streamUrl,
      headers: {'Authorization': _authHeader},
      quality: preferred,
    );
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) =>
      searchTracks('', limit: 25);
}
