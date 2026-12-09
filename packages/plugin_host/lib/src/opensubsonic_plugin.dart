import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'plugin_security.dart';

/// OpenSubsonic / Navidrome [MusicProviderPlugin] communicating strictly
/// through an [AllowlistedHttpClient].
class OpenSubsonicPlugin implements MusicProviderPlugin {
  OpenSubsonicPlugin({
    required Uri baseUrl,
    required String username,
    required String token,
    required String salt,
    AllowlistedHttpClient? httpClient,
    this.apiVersion = '1.16.1',
    this.clientName = 'musicplayer',
  })  : _baseUrl = baseUrl,
        // ignore: prefer_initializing_formals
        _username = username,
        // ignore: prefer_initializing_formals
        _token = token,
        // ignore: prefer_initializing_formals
        _salt = salt,
        _http = httpClient ??
            AllowlistedHttpClient(allowedDomains: {baseUrl.host}),
        manifest = PluginManifest(
          id: 'opensubsonic',
          name: 'OpenSubsonic / Navidrome',
          version: '1.0.0',
          capabilities: const {
            PluginCapability.contentResolver,
            PluginCapability.chartProvider,
          },
          allowedDomains: {baseUrl.host},
          configSchema: const [
            PluginConfigField(
              key: 'url',
              label: 'Server URL',
              type: PluginFieldType.url,
              required: true,
              hint: 'https://music.example.com',
            ),
            PluginConfigField(
              key: 'username',
              label: 'Username',
              type: PluginFieldType.text,
              required: true,
            ),
            PluginConfigField(
              key: 'token',
              label: 'Token',
              type: PluginFieldType.secret,
              required: true,
            ),
            PluginConfigField(
              key: 'salt',
              label: 'Salt',
              type: PluginFieldType.secret,
              required: true,
            ),
          ],
        );

  final Uri _baseUrl;
  final String _username;
  final String _token;
  final String _salt;
  final AllowlistedHttpClient _http;
  final String apiVersion;
  final String clientName;

  @override
  final PluginManifest manifest;

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final uri = _endpoint(
      'search3.view',
      extra: {
        'query': query,
        'songCount': '$limit',
        'albumCount': '0',
        'artistCount': '0',
      },
    );
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw StateError('OpenSubsonic search failed (${response.statusCode})');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final subsonic = decoded['subsonic-response'] as Map<String, dynamic>?;
    if (subsonic == null || subsonic['status'] != 'ok') {
      return const [];
    }
    final searchResult = subsonic['searchResult3'] as Map<String, dynamic>?;
    final songs = searchResult?['song'] as List<dynamic>? ?? const [];
    return songs
        .whereType<Map<String, dynamic>>()
        .map(_songToTrack)
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final extra = <String, String>{'id': providerTrackId};
    if (preferred == AudioQuality.low) {
      extra['maxBitRate'] = '128';
    } else if (preferred == AudioQuality.medium) {
      extra['maxBitRate'] = '192';
    } else if (preferred == AudioQuality.high) {
      extra['maxBitRate'] = '320';
    }
    final uri = _endpoint('stream.view', extra: extra);
    return ResolvedStream(url: uri, quality: preferred);
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    final uri = _endpoint('getRandomSongs.view', extra: {'size': '25'});
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      return const [];
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final subsonic = decoded['subsonic-response'] as Map<String, dynamic>?;
    final randomSongs = subsonic?['randomSongs'] as Map<String, dynamic>?;
    final songs = randomSongs?['song'] as List<dynamic>? ?? const [];
    return songs
        .whereType<Map<String, dynamic>>()
        .map(_songToTrack)
        .toList(growable: false);
  }

  Uri _endpoint(String method, {Map<String, String> extra = const {}}) {
    final basePath = _baseUrl.path.endsWith('/')
        ? _baseUrl.path.substring(0, _baseUrl.path.length - 1)
        : _baseUrl.path;
    return _baseUrl.replace(
      path: '$basePath/rest/$method',
      queryParameters: <String, String>{
        'u': _username,
        't': _token,
        's': _salt,
        'v': apiVersion,
        'c': clientName,
        'f': 'json',
        ...extra,
      },
    );
  }

  Track _songToTrack(Map<String, dynamic> song) {
    final id = (song['id'] ?? '').toString();
    final title = (song['title'] ?? 'Unknown Title').toString();
    final artist = (song['artist'] ?? 'Unknown Artist').toString();
    final album = song['album']?.toString();
    final durationSec = (song['duration'] as num?)?.toInt() ?? 0;
    final bitRate = (song['bitRate'] as num?)?.toInt();
    final suffix = song['suffix']?.toString();
    final coverArtId = song['coverArt']?.toString();
    final artworkUri = coverArtId == null || coverArtId.isEmpty
        ? null
        : _endpoint('getCoverArt.view', extra: {'id': coverArtId});

    return Track(
      id: id,
      sourceId: manifest.id,
      title: title,
      artist: artist,
      album: album,
      duration: Duration(seconds: durationSec),
      artworkUri: artworkUri,
      bitrate: bitRate,
      format: suffix,
    );
  }
}
