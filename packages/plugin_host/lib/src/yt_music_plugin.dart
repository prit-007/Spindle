import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';

/// YouTube Music streaming & search [MusicProviderPlugin] backed by a
/// configurable Piped/Invidious REST API instance (no bundled Deno/cipher
/// solver required).
class YtMusicPlugin with NoLyricsPluginMixin implements MusicProviderPlugin {
  YtMusicPlugin({
    String instanceBaseUrl = defaultInstanceUrl,
    List<String>? fallbackInstanceUrls,
    AllowlistedHttpClient? httpClient,
  }) : _baseUri = Uri.parse(instanceBaseUrl),
       _mirrorUris = _buildMirrorUris(
         instanceBaseUrl,
         fallbackInstanceUrls ??
             (httpClient != null ? [instanceBaseUrl] : null),
       ),
       _http =
           httpClient ??
           AllowlistedHttpClient(
             allowedDomains: _buildMirrorUris(
               instanceBaseUrl,
               fallbackInstanceUrls,
             ).map((u) => u.host).toSet(),
           );

  /// Default public Piped API endpoint.
  static const String defaultInstanceUrl = 'https://pipedapi.kavin.rocks';

  static const List<String> _defaultMirrors = <String>[
    defaultInstanceUrl,
    'https://pipedapi.adminforge.de',
    'https://api.piped.private.coffee',
  ];

  static List<Uri> _buildMirrorUris(
    String primaryUrl,
    List<String>? overrides,
  ) {
    final candidates =
        overrides ??
        (primaryUrl == defaultInstanceUrl ? _defaultMirrors : [primaryUrl]);
    final uris = <Uri>[];
    final seen = <String>{};
    for (final raw in [primaryUrl, ...candidates]) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty || !seen.add(trimmed)) continue;
      uris.add(Uri.parse(trimmed));
    }
    return uris;
  }

  final Uri _baseUri;
  final List<Uri> _mirrorUris;
  final AllowlistedHttpClient _http;

  @override
  PluginManifest get manifest => PluginManifest(
    id: 'ytmusic',
    name: 'YouTube Music',
    version: '1.0.0',
    capabilities: const {
      PluginCapability.contentResolver,
      PluginCapability.metadataProvider,
      PluginCapability.audioSource,
      PluginCapability.chartProvider,
      PluginCapability.searchSuggestionProvider,
    },
    allowedDomains: {_baseUri.host},
    configSchema: const [
      PluginConfigField(
        key: 'instanceUrl',
        label: 'Piped / Invidious Instance URL',
        type: PluginFieldType.url,
        defaultValue: defaultInstanceUrl,
      ),
    ],
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final response = await _getWithMirrorFallback(
      'search',
      queryParameters: {'q': trimmed, 'filter': 'music_songs'},
      errorLabel: 'YouTube Music search failed',
    );

    final decoded = jsonDecode(response.body);
    final items = switch (decoded) {
      {'items': final List<dynamic> list} => list,
      final List<dynamic> list => list,
      _ => const <dynamic>[],
    };

    return items
        .whereType<Map<String, dynamic>>()
        .take(limit)
        .map(_itemToTrack)
        .whereType<Track>()
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final videoId = _extractVideoId(providerTrackId);
    final response = await _getWithMirrorFallback(
      'streams/$videoId',
      errorLabel: 'YouTube Music stream lookup failed',
    );

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid stream response payload');
    }

    final rawStreams =
        (decoded['audioStreams'] as List<dynamic>?) ??
        (decoded['adaptiveFormats'] as List<dynamic>?) ??
        const [];

    final audioCandidates = rawStreams
        .whereType<Map<String, dynamic>>()
        .where((s) {
          final url = s['url']?.toString() ?? '';
          if (url.isEmpty) return false;
          final mime = (s['mimeType'] ?? s['type'] ?? '').toString();
          return mime.isEmpty || mime.startsWith('audio/');
        })
        .toList(growable: false);

    if (audioCandidates.isEmpty) {
      throw const TrackNotFoundException('No audio streams returned for track');
    }

    audioCandidates.sort((a, b) {
      final bitrateA = (a['bitrate'] as num?)?.toInt() ?? 0;
      final bitrateB = (b['bitrate'] as num?)?.toInt() ?? 0;
      return bitrateA.compareTo(bitrateB);
    });

    final chosen = switch (preferred) {
      AudioQuality.low => audioCandidates.first,
      AudioQuality.medium =>
        audioCandidates[(audioCandidates.length / 2).floor().clamp(
          0,
          audioCandidates.length - 1,
        )],
      AudioQuality.high || AudioQuality.lossless => audioCandidates.last,
    };

    final streamUrl = Uri.parse(chosen['url'].toString());
    final bitrateBps = (chosen['bitrate'] as num?)?.toInt();
    final codec = chosen['codec']?.toString();

    return ResolvedStream(
      url: streamUrl,
      protocol: StreamProtocol.progressive,
      quality: preferred,
      codec: codec,
      bitrateKbps: bitrateBps == null ? null : (bitrateBps / 1000).round(),
    );
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    try {
      final response = await _getWithMirrorFallback(
        'trending',
        queryParameters: const {'region': 'US'},
        errorLabel: 'YouTube Music trending lookup failed',
      );
      final decoded = jsonDecode(response.body);
      if (decoded is! List<dynamic>) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .take(25)
          .map(_itemToTrack)
          .whereType<Track>()
          .toList(growable: false);
    } on Object {
      return const [];
    }
  }

  Future<dynamic> _getWithMirrorFallback(
    String relativePath, {
    Map<String, String>? queryParameters,
    required String errorLabel,
  }) async {
    Object? lastError;
    for (final base in _mirrorUris) {
      final basePath = base.path == '/'
          ? ''
          : base.path.endsWith('/')
          ? base.path.substring(0, base.path.length - 1)
          : base.path;
      final uri = base.replace(
        path: '$basePath/$relativePath',
        queryParameters: queryParameters,
      );
      try {
        final response = await _http.get(uri);
        if (response.statusCode == 200) {
          return response;
        }
        lastError = PluginNetworkException(
          '$errorLabel (${response.statusCode})',
          statusCode: response.statusCode,
        );
      } on Object catch (error) {
        lastError = error;
      }
    }
    if (lastError != null) {
      throw lastError;
    }
    throw PluginNetworkException(errorLabel);
  }

  Track? _itemToTrack(Map<String, dynamic> item) {
    final rawId = (item['videoId'] ?? item['url'] ?? item['id'] ?? '')
        .toString();
    final id = _extractVideoId(rawId);
    if (id.isEmpty) return null;

    final title = (item['title'] ?? 'Unknown Title').toString();
    final artist = (item['uploaderName'] ?? item['author'] ?? 'YouTube Music')
        .toString();
    final durationSec =
        (item['duration'] as num?)?.toInt() ??
        (item['lengthSeconds'] as num?)?.toInt() ??
        0;
    final thumb =
        (item['thumbnail'] ??
                ((item['videoThumbnails'] as List<dynamic>?)?.firstOrNull
                    as Map<String, dynamic>?)?['url'])
            ?.toString();

    return Track(
      id: id,
      title: title,
      artist: artist,
      album: 'YouTube Music',
      duration: Duration(seconds: durationSec < 0 ? 0 : durationSec),
      artworkUri: thumb == null || thumb.isEmpty ? null : Uri.tryParse(thumb),
      sourceId: 'ytmusic',
      format: 'opus',
    );
  }

  static String _extractVideoId(String raw) {
    if (raw.contains('v=')) {
      final uri = Uri.tryParse(raw);
      final v = uri?.queryParameters['v'];
      if (v != null && v.isNotEmpty) return v;
    }
    if (raw.startsWith('/watch/')) {
      return raw.substring('/watch/'.length);
    }
    return raw.trim();
  }
}
