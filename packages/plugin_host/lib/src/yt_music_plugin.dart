import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'plugin_security.dart';

/// YouTube Music streaming & search [MusicProviderPlugin] backed by a
/// configurable Piped/Invidious REST API instance (no bundled Deno/cipher
/// solver required).
class YtMusicPlugin implements MusicProviderPlugin {
  YtMusicPlugin({
    String instanceBaseUrl = defaultInstanceUrl,
    AllowlistedHttpClient? httpClient,
  }) : _baseUri = Uri.parse(instanceBaseUrl),
       _http =
           httpClient ??
           AllowlistedHttpClient(
             allowedDomains: {Uri.parse(instanceBaseUrl).host},
           );

  /// Default public Piped API endpoint.
  static const String defaultInstanceUrl = 'https://pipedapi.kavin.rocks';

  final Uri _baseUri;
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

    final uri = _baseUri.replace(
      path: '${_normalizedBasePath()}/search',
      queryParameters: {
        'q': trimmed,
        'filter': 'music_songs',
      },
    );
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw PluginNetworkException(
        'YouTube Music search failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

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
    final uri = _baseUri.replace(
      path: '${_normalizedBasePath()}/streams/$videoId',
    );
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw PluginNetworkException(
        'YouTube Music stream lookup failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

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
      throw const TrackNotFoundException(
        'No audio streams returned for track',
      );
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
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    final uri = _baseUri.replace(
      path: '${_normalizedBasePath()}/trending',
      queryParameters: const {'region': 'US'},
    );
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      return const [];
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic>) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .take(25)
        .map(_itemToTrack)
        .whereType<Track>()
        .toList(growable: false);
  }

  String _normalizedBasePath() {
    final p = _baseUri.path;
    if (p.isEmpty || p == '/') return '';
    return p.endsWith('/') ? p.substring(0, p.length - 1) : p;
  }

  Track? _itemToTrack(Map<String, dynamic> item) {
    final rawId =
        (item['videoId'] ?? item['url'] ?? item['id'] ?? '').toString();
    final id = _extractVideoId(rawId);
    if (id.isEmpty) return null;

    final title = (item['title'] ?? 'Unknown Title').toString();
    final artist =
        (item['uploaderName'] ?? item['author'] ?? 'YouTube Music').toString();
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
