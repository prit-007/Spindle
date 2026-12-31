import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';

import 'plugin_security.dart';
import 'youtube_cipher_solver.dart';

/// YouTube Music streaming & search [MusicProviderPlugin] backed by YouTube's
/// InnerTube API (`WEB_REMIX` for search, `ANDROID_VR` / `IOS` for direct
/// audio streams) with automatic fallback to Piped/Invidious REST mirrors
/// (no bundled Deno/cipher solver required).
class YtMusicPlugin with NoLyricsPluginMixin implements MusicProviderPlugin {
  YtMusicPlugin({
    String instanceBaseUrl = defaultInstanceUrl,
    List<String>? fallbackInstanceUrls,
    AllowlistedHttpClient? httpClient,
    this.cipherCacheFile,
    this.nTransformEvaluator,
    this.onDiagnosticLog,
    this.hl = 'en',
    this.gl = 'US',
  }) : _baseUri = Uri.parse(instanceBaseUrl),
       _mirrorUris = _buildMirrorUris(
         instanceBaseUrl,
         fallbackInstanceUrls ??
             (httpClient != null ? [instanceBaseUrl] : null),
       ),
       _http =
           httpClient ??
           AllowlistedHttpClient(
             allowedDomains: {
               'music.youtube.com',
               'www.youtube.com',
               ..._buildMirrorUris(
                 instanceBaseUrl,
                 fallbackInstanceUrls,
               ).map((u) => u.host),
             },
           );

  /// Language and region codes forwarded to InnerTube requests.
  final String hl;
  final String gl;
  String? _visitorId;

  Map<String, String> _webRemixHeaders() => {
    'Content-Type': 'application/json',
    'Origin': 'https://music.youtube.com',
    'Referer': 'https://music.youtube.com/',
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    if (_visitorId != null && _visitorId!.isNotEmpty)
      'X-Goog-Visitor-Id': _visitorId!,
  };

  void _captureVisitorId(Map<String, String> headers, [dynamic decoded]) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'x-goog-visitor-id' &&
          entry.value.trim().isNotEmpty) {
        _visitorId = entry.value.trim();
        return;
      }
    }
    if (decoded is Map<String, dynamic>) {
      final ctx = decoded['responseContext'] as Map<String, dynamic>?;
      final visitorData = ctx?['visitorData']?.toString().trim();
      if (visitorData != null && visitorData.isNotEmpty) {
        _visitorId = visitorData;
      }
    }
  }

  /// Default public Piped API fallback endpoint.
  static const String defaultInstanceUrl = 'https://pipedapi.kavin.rocks';

  static const String _innertubeSearchUrl =
      'https://music.youtube.com/youtubei/v1/search?prettyPrint=false';
  static const String _innertubeNextUrl =
      'https://music.youtube.com/youtubei/v1/next?prettyPrint=false';
  static const String _songsSearchParams = 'EgWKAQIIAWoKEAMQBBAJEAoQBQ==';

  static const List<String> _defaultMirrors = <String>[
    defaultInstanceUrl,
    'https://pipedapi.adminforge.de',
    'https://api.piped.private.coffee',
    'https://inv.nadeko.net/api/v1',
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
  final File? cipherCacheFile;
  final YouTubeNTransformEvaluator? nTransformEvaluator;
  final void Function(String message)? onDiagnosticLog;
  final Map<String, ({ResolvedStream stream, DateTime expiresAt})>
  _streamCache = {};
  final Map<String, DateTime> _clientCooldownUntil = {};
  static const Duration _clientCooldownDuration = Duration(minutes: 5);
  late final YouTubeCipherSolver _cipherSolver = YouTubeCipherSolver(
    httpClient: _http,
    cacheFile: cipherCacheFile,
    jsEvaluator: nTransformEvaluator,
  );

  /// Clears any cached stream URL for [providerTrackId] (e.g., on HTTP 403).
  void invalidateStreamCache(String providerTrackId) {
    final videoId = _extractVideoId(providerTrackId);
    _streamCache.removeWhere((key, _) => key.startsWith('$videoId|'));
  }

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
    allowedDomains: {
      'music.youtube.com',
      'www.youtube.com',
      _baseUri.host,
      ..._mirrorUris.map((u) => u.host),
    },
    configSchema: const [
      PluginConfigField(
        key: 'instanceUrl',
        label: 'Piped / Invidious Instance URL',
        type: PluginFieldType.url,
        defaultValue: defaultInstanceUrl,
      ),
    ],
  );

  /// Fetches true YTM Radio / Up Next tracks via `/youtubei/v1/next` using
  /// `playlistId = RDAMVM<videoId>`, returning both tracks and any automix
  /// `nextRadioContinuationData.continuation` token for infinite radio.
  Future<({List<Track> tracks, String? continuation})> fetchRadioPage(
    Track seed, {
    int limit = 20,
    String? continuation,
  }) async {
    if (!_http.isHostAllowed('music.youtube.com') || limit <= 0) {
      return (tracks: const <Track>[], continuation: null);
    }
    var seedVideoId =
        (seed.sourceId == 'ytmusic' ||
            seed.sourceId == 'yt_music' ||
            RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(seed.id))
        ? seed.id
        : null;
    if (seedVideoId == null && continuation == null) {
      final q = '${seed.artist} ${seed.title}'.trim();
      if (q.isEmpty) return (tracks: const <Track>[], continuation: null);
      final matches = await searchTracks(q, limit: 1);
      if (matches.isEmpty) {
        return (tracks: const <Track>[], continuation: null);
      }
      seedVideoId = matches.first.id;
    }

    try {
      final payload = <String, dynamic>{
        'context': {
          'client': {
            'clientName': 'WEB_REMIX',
            'clientVersion': '1.20241218.01.00',
            'hl': hl,
            'gl': gl,
          },
        },
        'isAudioOnly': true,
      };
      if (continuation != null && continuation.isNotEmpty) {
        payload['continuation'] = continuation;
      } else if (seedVideoId != null) {
        payload['videoId'] = seedVideoId;
        payload['playlistId'] = 'RDAMVM$seedVideoId';
      }

      final response = await _http.post(
        Uri.parse(_innertubeNextUrl),
        headers: _webRemixHeaders(),
        body: jsonEncode(payload),
      );
      if (response.statusCode != 200) {
        return (tracks: const <Track>[], continuation: null);
      }
      final decoded = jsonDecode(response.body);
      _captureVisitorId(response.headers, decoded);
      final renderers = <Map<String, dynamic>>[];
      _collectPanelVideoRenderers(decoded, renderers);
      final nextContinuation = _extractRadioContinuation(decoded);
      final out = <Track>[];
      final seen = <String>{?seedVideoId};
      for (final r in renderers) {
        if (out.length >= limit) break;
        final track = _panelVideoToTrack(r);
        if (track == null || !seen.add(track.id)) continue;
        out.add(track);
      }
      return (tracks: out, continuation: nextContinuation);
    } on Exception {
      return (tracks: const <Track>[], continuation: null);
    }
  }

  /// Fetches true YTM Radio / Up Next tracks via `/youtubei/v1/next`.
  Future<List<Track>> fetchRadioTracks(
    Track seed, {
    int limit = 20,
    String? continuation,
  }) async {
    final page = await fetchRadioPage(
      seed,
      limit: limit,
      continuation: continuation,
    );
    return page.tracks;
  }

  static String? _extractRadioContinuation(dynamic node) {
    if (node is Map<String, dynamic>) {
      final continuations = node['continuations'];
      if (continuations is List<dynamic>) {
        for (final entry in continuations.whereType<Map<String, dynamic>>()) {
          final radio =
              (entry['nextRadioContinuationData']
                      as Map<String, dynamic>?)?['continuation']
                  ?.toString();
          if (radio != null && radio.isNotEmpty) return radio;
          final next =
              (entry['nextContinuationData']
                      as Map<String, dynamic>?)?['continuation']
                  ?.toString();
          if (next != null && next.isNotEmpty) return next;
        }
      }
      for (final value in node.values) {
        final found = _extractRadioContinuation(value);
        if (found != null) return found;
      }
    } else if (node is List<dynamic>) {
      for (final item in node) {
        final found = _extractRadioContinuation(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  static void _collectPanelVideoRenderers(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (node is Map<String, dynamic>) {
      final renderer = node['playlistPanelVideoRenderer'];
      if (renderer is Map<String, dynamic>) {
        out.add(renderer);
        return;
      }
      for (final value in node.values) {
        _collectPanelVideoRenderers(value, out);
      }
    } else if (node is List<dynamic>) {
      for (final item in node) {
        _collectPanelVideoRenderers(item, out);
      }
    }
  }

  static Track? _panelVideoToTrack(Map<String, dynamic> r) {
    final videoId = r['videoId']?.toString().trim();
    if (videoId == null || videoId.isEmpty) return null;
    final title = _runsText(r['title']);
    if (title == null || title.isEmpty) return null;

    final bylineRuns =
        (r['longBylineText'] as Map<String, dynamic>?)?['runs']
            as List<dynamic>? ??
        (r['shortBylineText'] as Map<String, dynamic>?)?['runs']
            as List<dynamic>? ??
        const <dynamic>[];
    final parts = <String>[];
    String? album;
    for (final run in bylineRuns) {
      if (run is! Map<String, dynamic>) continue;
      final t = run['text']?.toString().trim() ?? '';
      if (t.isEmpty || t == '•' || t == '·') continue;
      final pageType =
          ((((run['navigationEndpoint']
                              as Map<String, dynamic>?)?['browseEndpoint']
                          as Map<
                            String,
                            dynamic
                          >?)?['browseEndpointContextSupportedConfigs']
                      as Map<
                        String,
                        dynamic
                      >?)?['browseEndpointContextMusicConfig']
                  as Map<String, dynamic>?)?['pageType']
              ?.toString();
      if (pageType == 'MUSIC_PAGE_TYPE_ALBUM') {
        album ??= t;
      }
      parts.add(t);
    }
    final artist = parts.isNotEmpty ? parts.first : 'YouTube Music';
    var duration = Duration.zero;
    for (var i = 1; i < parts.length; i++) {
      final parsedDur = _parseDurationText(parts[i]);
      if (parsedDur > Duration.zero) {
        duration = parsedDur;
      } else if (!RegExp(r'^\d{4}$').hasMatch(parts[i])) {
        album ??= parts[i];
      }
    }
    if (duration == Duration.zero) {
      final lenText = _runsText(r['lengthText']);
      if (lenText != null) {
        duration = _parseDurationText(lenText);
      }
    }
    final thumbs =
        (r['thumbnail'] as Map<String, dynamic>?)?['thumbnails']
            as List<dynamic>?;
    final thumbUrl = (thumbs?.lastOrNull as Map<String, dynamic>?)?['url']
        ?.toString();
    return Track(
      id: videoId,
      sourceId: 'ytmusic',
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artworkUri: thumbUrl == null ? null : Uri.tryParse(thumbUrl),
    );
  }

  static String? _runsText(dynamic node) {
    if (node is! Map<String, dynamic>) return null;
    final runs = node['runs'] as List<dynamic>?;
    if (runs == null || runs.isEmpty) {
      return node['simpleText']?.toString().trim();
    }
    final buffer = StringBuffer();
    for (final run in runs) {
      if (run is Map<String, dynamic>) {
        buffer.write(run['text']?.toString() ?? '');
      }
    }
    final text = buffer.toString().trim();
    return text.isEmpty ? null : text;
  }

  static Duration _parseDurationText(String raw) {
    final segments = raw.trim().split(':');
    if (segments.length < 2 || segments.length > 3) return Duration.zero;
    final nums = <int>[];
    for (final s in segments) {
      final v = int.tryParse(s);
      if (v == null || v < 0) return Duration.zero;
      nums.add(v);
    }
    if (nums.length == 2) {
      return Duration(minutes: nums[0], seconds: nums[1]);
    }
    return Duration(hours: nums[0], minutes: nums[1], seconds: nums[2]);
  }

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    if (_http.isHostAllowed('music.youtube.com')) {
      try {
        final innertubeTracks = await _searchInnertube(trimmed, limit: limit);
        if (innertubeTracks.isNotEmpty) {
          return innertubeTracks;
        }
      } on Exception {
        // Fall through to Piped / Invidious mirrors.
      }
    }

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

  /// Searches YouTube Music for an artist portrait thumbnail URI.
  ///
  /// Uses InnerTube `WEB_REMIX` Artists search (`params: EgWKAQIgAWoKEAMQBBAJEAoQBQ==`).
  /// Returns `null` if the host is not allowlisted, the request fails, or no
  /// thumbnail is present.
  Future<Uri?> fetchArtistImage(String artistName) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty || !_http.isHostAllowed('music.youtube.com')) {
      return null;
    }
    try {
      final response = await _http.post(
        Uri.parse(_innertubeSearchUrl),
        headers: _webRemixHeaders(),
        body: jsonEncode({
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241218.01.00',
              'hl': hl,
              'gl': gl,
            },
          },
          'query': trimmed,
          'params': 'EgWKAQIgAWoKEAMQBBAJEAoQBQ==',
        }),
      );
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      _captureVisitorId(response.headers, decoded);
      final url = _findFirstArtistThumbnailUrl(decoded);
      if (url == null || url.isEmpty) return null;
      return Uri.tryParse(url);
    } on Exception {
      return null;
    }
  }

  static String? _findFirstArtistThumbnailUrl(dynamic node) {
    if (node is Map<String, dynamic>) {
      for (final key in const [
        'musicCardShelfRenderer',
        'musicResponsiveListItemRenderer',
      ]) {
        final renderer = node[key];
        if (renderer is Map<String, dynamic>) {
          final thumbs =
              (((renderer['thumbnail']
                              as Map<
                                String,
                                dynamic
                              >?)?['musicThumbnailRenderer']
                          as Map<String, dynamic>?)?['thumbnail']
                      as Map<String, dynamic>?)?['thumbnails']
                  as List<dynamic>?;
          final url = (thumbs?.lastOrNull as Map<String, dynamic>?)?['url']
              ?.toString();
          if (url != null && url.isNotEmpty) return url;
        }
      }
      for (final value in node.values) {
        final found = _findFirstArtistThumbnailUrl(value);
        if (found != null) return found;
      }
    } else if (node is List<dynamic>) {
      for (final item in node) {
        final found = _findFirstArtistThumbnailUrl(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final videoId = _extractVideoId(providerTrackId);
    final cacheKey = '$videoId|${preferred.name}';
    final now = DateTime.now();
    final cached = _streamCache[cacheKey];
    if (cached != null && now.isBefore(cached.expiresAt)) {
      return cached.stream;
    }

    var activeClients = _innertubePlayerClients
        .where((c) {
          final name = c['clientName'].toString();
          final until = _clientCooldownUntil[name];
          return until == null || !now.isBefore(until);
        })
        .toList(growable: false);
    if (activeClients.isEmpty) {
      _clientCooldownUntil.clear();
      activeClients = _innertubePlayerClients;
    }

    for (final client in activeClients) {
      final host = (client['endpointHost'] ?? 'www.youtube.com').toString();
      if (!_http.isHostAllowed(host)) continue;
      final clientName = client['clientName'].toString();
      try {
        final resolved = await _resolveInnertubeStream(
          videoId,
          client: client,
          preferred: preferred,
        );
        if (resolved != null) {
          _cacheResolvedStream(cacheKey, resolved, now);
          return resolved;
        }
        _clientCooldownUntil[clientName] = now.add(_clientCooldownDuration);
      } on Exception catch (error) {
        onDiagnosticLog?.call(
          'YtMusicPlugin: $clientName failed for $videoId: $error',
        );
        _clientCooldownUntil[clientName] = now.add(_clientCooldownDuration);
      }
    }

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

    final resolved = _selectBestAudioStream(rawStreams, preferred: preferred);
    _cacheResolvedStream(cacheKey, resolved, now);
    return resolved;
  }

  void _cacheResolvedStream(
    String cacheKey,
    ResolvedStream stream,
    DateTime now,
  ) {
    final expireRaw = int.tryParse(stream.url.queryParameters['expire'] ?? '');
    final expiresAt = expireRaw != null
        ? DateTime.fromMillisecondsSinceEpoch(expireRaw * 1000)
              .subtract(const Duration(seconds: 60))
        : now.add(const Duration(minutes: 15));
    if (expiresAt.isAfter(now)) {
      if (_streamCache.length >= 64) {
        _streamCache.remove(_streamCache.keys.first);
      }
      _streamCache[cacheKey] = (stream: stream, expiresAt: expiresAt);
    }
  }

  ResolvedStream _selectBestAudioStream(
    List<dynamic> rawStreams, {
    required AudioQuality preferred,
    Map<String, String> headers = const {},
  }) {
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
    final codec = _extractCodec(chosen);

    return ResolvedStream(
      url: streamUrl,
      protocol: StreamProtocol.progressive,
      quality: preferred,
      codec: codec,
      bitrateKbps: bitrateBps == null ? null : (bitrateBps / 1000).round(),
      headers: headers,
    );
  }

  static String? _extractCodec(Map<String, dynamic> stream) {
    final explicit = stream['codec']?.toString().trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final mime = (stream['mimeType'] ?? stream['type'] ?? '').toString();
    final match = RegExp(r'codecs="([^"]+)"').firstMatch(mime);
    return match?.group(1);
  }

  Future<List<Track>> _searchInnertube(
    String query, {
    required int limit,
  }) async {
    final songs = await _queryInnertube(
      query,
      params: _songsSearchParams,
      limit: limit,
    );
    if (songs.length >= 5 || songs.length >= limit) {
      return songs;
    }
    final unfiltered = await _queryInnertube(query, limit: limit);
    if (unfiltered.isEmpty) {
      return songs;
    }
    final seen = <String>{for (final t in songs) t.id};
    return [
      ...songs,
      for (final t in unfiltered)
        if (seen.add(t.id)) t,
    ].take(limit).toList(growable: false);
  }

  Future<List<Track>> _queryInnertube(
    String query, {
    String? params,
    required int limit,
  }) async {
    final response = await _http.post(
      Uri.parse(_innertubeSearchUrl),
      headers: _webRemixHeaders(),
      body: jsonEncode({
        'context': {
          'client': {
            'clientName': 'WEB_REMIX',
            'clientVersion': '1.20241218.01.00',
            'hl': hl,
            'gl': gl,
          },
        },
        'query': query,
        'params': ?params,
      }),
    );
    if (response.statusCode != 200) {
      throw PluginNetworkException(
        'InnerTube search failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    final decoded = jsonDecode(response.body);
    _captureVisitorId(response.headers, decoded);
    if (decoded is! Map<String, dynamic>) return const [];
    final items = <Map<String, dynamic>>[];
    _collectResponsiveListItems(decoded, items);
    final seen = <String>{};
    final tracks = <Track>[];
    for (final item in items) {
      final track = _innertubeItemToTrack(item);
      if (track != null && seen.add(track.id)) {
        tracks.add(track);
        if (tracks.length >= limit) break;
      }
    }
    return tracks;
  }

  static void _collectResponsiveListItems(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (node is Map<String, dynamic>) {
      final card = node['musicCardShelfRenderer'];
      if (card is Map<String, dynamic>) {
        final onTap = card['onTap'] as Map<String, dynamic>?;
        final watchId =
            (onTap?['watchEndpoint'] as Map<String, dynamic>?)?['videoId']
                ?.toString();
        if (watchId != null && watchId.isNotEmpty) {
          final titleRuns =
              (card['title'] as Map<String, dynamic>?)?['runs']
                  as List<dynamic>?;
          final subRuns =
              (card['subtitle'] as Map<String, dynamic>?)?['runs']
                  as List<dynamic>?;
          out.add({
            'playlistItemData': {'videoId': watchId},
            if (card['thumbnail'] != null) 'thumbnail': card['thumbnail'],
            'flexColumns': [
              if (titleRuns != null)
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {'runs': titleRuns},
                  },
                },
              if (subRuns != null)
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {'runs': subRuns},
                  },
                },
            ],
          });
        }
      }
      final renderer = node['musicResponsiveListItemRenderer'];
      if (renderer is Map<String, dynamic>) {
        out.add(renderer);
        return;
      }
      for (final value in node.values) {
        _collectResponsiveListItems(value, out);
      }
    } else if (node is List<dynamic>) {
      for (final item in node) {
        _collectResponsiveListItems(item, out);
      }
    }
  }

  Track? _innertubeItemToTrack(Map<String, dynamic> item) {
    final playlistData = item['playlistItemData'] as Map<String, dynamic>?;
    final navVideoId =
        ((item['navigationEndpoint'] as Map<String, dynamic>?)?['watchEndpoint']
            as Map<String, dynamic>?)?['videoId'];
    final overlayVideoId =
        ((((((item['overlay']
                                as Map<
                                  String,
                                  dynamic
                                >?)?['musicItemThumbnailOverlayRenderer']
                            as Map<String, dynamic>?)?['content']
                        as Map<String, dynamic>?)?['musicPlayButtonRenderer']
                    as Map<String, dynamic>?)?['playNavigationEndpoint']
                as Map<String, dynamic>?)?['watchEndpoint']
            as Map<String, dynamic>?)?['videoId'];
    final videoId =
        (playlistData?['videoId'] ?? navVideoId ?? overlayVideoId ?? '')
            .toString();
    if (videoId.isEmpty) return null;

    final flexColumns = (item['flexColumns'] as List<dynamic>?) ?? const [];
    final title = _extractFlexColumnText(flexColumns, 0);
    if (title.isEmpty) return null;

    final subtitleRuns = _extractFlexColumnRuns(flexColumns, 1);
    final parts = <String>[];
    final current = StringBuffer();
    for (final run in subtitleRuns) {
      if (run == ' • ' || run == '•') {
        final segment = current.toString().trim();
        if (segment.isNotEmpty) parts.add(segment);
        current.clear();
      } else {
        current.write(run);
      }
    }
    final last = current.toString().trim();
    if (last.isNotEmpty) parts.add(last);

    Duration duration = Duration.zero;
    if (parts.isNotEmpty) {
      final parsed = _parseClockDuration(parts.last);
      if (parsed != null) {
        duration = parsed;
        parts.removeLast();
      }
    }

    // Filter out leading type labels like "Song" / "Video" if present.
    if (parts.isNotEmpty &&
        const {
          'song',
          'video',
          'single',
          'ep',
        }.contains(parts.first.toLowerCase())) {
      parts.removeAt(0);
    }

    final artist = parts.isNotEmpty ? parts.first : 'YouTube Music';
    final album = parts.length > 1 ? parts[1] : 'YouTube Music';

    final thumbs =
        (((item['thumbnail']
                        as Map<String, dynamic>?)?['musicThumbnailRenderer']
                    as Map<String, dynamic>?)?['thumbnail']
                as Map<String, dynamic>?)?['thumbnails']
            as List<dynamic>?;
    final thumbUrl = (thumbs?.lastOrNull as Map<String, dynamic>?)?['url']
        ?.toString();

    return Track(
      id: videoId,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artworkUri: thumbUrl == null || thumbUrl.isEmpty
          ? null
          : Uri.tryParse(thumbUrl),
      sourceId: 'ytmusic',
      format: 'opus',
    );
  }

  static List<String> _extractFlexColumnRuns(List<dynamic> columns, int index) {
    if (index >= columns.length) return const [];
    final col = columns[index] as Map<String, dynamic>?;
    final renderer =
        col?['musicResponsiveListItemFlexColumnRenderer']
            as Map<String, dynamic>?;
    final runs =
        (renderer?['text'] as Map<String, dynamic>?)?['runs'] as List<dynamic>?;
    if (runs == null) return const [];
    return [
      for (final run in runs.whereType<Map<String, dynamic>>())
        if (run['text'] != null) run['text'].toString(),
    ];
  }

  static String _extractFlexColumnText(List<dynamic> columns, int index) {
    return _extractFlexColumnRuns(columns, index).join().trim();
  }

  static Duration? _parseClockDuration(String raw) {
    final segments = raw.trim().split(':');
    if (segments.length < 2 || segments.length > 3) return null;
    final nums = [for (final s in segments) int.tryParse(s)];
    if (nums.any((n) => n == null || n < 0)) return null;
    if (nums.length == 2) {
      return Duration(minutes: nums[0]!, seconds: nums[1]!);
    }
    return Duration(hours: nums[0]!, minutes: nums[1]!, seconds: nums[2]!);
  }

  static const List<Map<String, dynamic>> _innertubePlayerClients = [
    {
      'clientName': 'ANDROID_VR',
      'clientVersion': '1.60.19',
      'xClientName': '28',
      'endpointHost': 'www.youtube.com',
      'deviceMake': 'Oculus',
      'deviceModel': 'Quest 3',
      'androidSdkVersion': 32,
      'osName': 'Android',
      'osVersion': '12L',
      'hl': 'en',
      'gl': 'US',
      'userAgent': 'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
    },
    {
      'clientName': 'IOS',
      'clientVersion': '20.10.4',
      'xClientName': '5',
      'endpointHost': 'www.youtube.com',
      'deviceMake': 'Apple',
      'deviceModel': 'iPhone16,2',
      'osName': 'iPhone',
      'osVersion': '18.3.2.22D82',
      'hl': 'en',
      'gl': 'US',
      'userAgent': 'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
    },
    {
      'clientName': 'ANDROID_MUSIC',
      'clientVersion': '8.10.52',
      'xClientName': '21',
      'endpointHost': 'music.youtube.com',
      'androidSdkVersion': 34,
      'osName': 'Android',
      'osVersion': '14',
      'hl': 'en',
      'gl': 'US',
      'userAgent': 'com.google.android.apps.youtube.music/8.10.52 (Linux; U; Android 14; gzip)',
    },
    {
      'clientName': 'WEB_REMIX',
      'clientVersion': '1.20250310.01.00',
      'xClientName': '67',
      'endpointHost': 'music.youtube.com',
      'usesSts': true,
      'hl': 'en',
      'gl': 'US',
      'userAgent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    },
    {
      'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
      'clientVersion': '2.0',
      'xClientName': '85',
      'endpointHost': 'www.youtube.com',
      'usesSts': true,
      'thirdParty': true,
      'hl': 'en',
      'gl': 'US',
      'userAgent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    },
  ];

  Future<ResolvedStream?> _resolveInnertubeStream(
    String videoId, {
    required Map<String, dynamic> client,
    required AudioQuality preferred,
  }) async {
    final userAgent = client['userAgent']?.toString() ?? 'Mozilla/5.0';
    final clientName = client['clientName'].toString();
    final clientVersion = client['clientVersion'].toString();
    final xClientName = client['xClientName']?.toString();
    final endpointHost = (client['endpointHost'] ?? 'www.youtube.com')
        .toString();
    final usesSts = client['usesSts'] == true;
    final useThirdParty = client['thirdParty'] == true;

    final clientPayload = Map<String, dynamic>.from(client)
      ..remove('userAgent')
      ..remove('xClientName')
      ..remove('endpointHost')
      ..remove('usesSts')
      ..remove('thirdParty')
      ..['hl'] = hl
      ..['gl'] = gl;
    if (_visitorId != null && _visitorId!.isNotEmpty) {
      clientPayload['visitorData'] = _visitorId!;
    }

    final sts = usesSts
        ? await _cipherSolver.resolveSignatureTimestamp(videoId)
        : null;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': userAgent,
      'X-YouTube-Client-Name': ?xClientName,
      'X-YouTube-Client-Version': clientVersion,
      if (_visitorId != null && _visitorId!.isNotEmpty)
        'X-Goog-Visitor-Id': _visitorId!,
      if (endpointHost == 'music.youtube.com') ...{
        'Origin': 'https://music.youtube.com',
        'Referer': 'https://music.youtube.com/',
      },
    };

    final playerUri = Uri.parse(
      'https://$endpointHost/youtubei/v1/player?prettyPrint=false',
    );
    final response = await _http.post(
      playerUri,
      headers: headers,
      body: jsonEncode({
        'context': {
          'client': clientPayload,
          if (useThirdParty)
            'thirdParty': {'embedUrl': 'https://www.youtube.com/'},
        },
        'videoId': videoId,
        'contentCheckOk': true,
        'racyCheckOk': true,
        if (sts != null)
          'playbackContext': {
            'contentPlaybackContext': {'signatureTimestamp': sts},
          },
      }),
    );
    if (response.statusCode != 200) {
      onDiagnosticLog?.call(
        'YtMusicPlugin: $clientName HTTP ${response.statusCode} for $videoId',
      );
      return null;
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    _captureVisitorId(response.headers, decoded);
    final playabilityMap =
        decoded['playabilityStatus'] as Map<String, dynamic>?;
    final playability = playabilityMap?['status']?.toString();
    if (playability != null && playability != 'OK') {
      final reason = playabilityMap?['reason']?.toString() ?? '';
      onDiagnosticLog?.call(
        'YtMusicPlugin: $clientName $playability ($reason) for $videoId',
      );
      return null;
    }
    final streamingData = decoded['streamingData'] as Map<String, dynamic>?;
    final adaptive =
        (streamingData?['adaptiveFormats'] as List<dynamic>?) ?? const [];
    final legacy = (streamingData?['formats'] as List<dynamic>?) ?? const [];
    final streamHeaders = <String, String>{
      'User-Agent': userAgent.replaceAll(',', ';'),
    };
    final directAudio = <Map<String, dynamic>>[];
    for (final f in adaptive.whereType<Map<String, dynamic>>()) {
      final rawUrl = f['url']?.toString() ?? '';
      final mime = (f['mimeType'] ?? '').toString();
      if (rawUrl.isEmpty || !mime.startsWith('audio/')) continue;
      final parsed = Uri.tryParse(rawUrl);
      if (parsed == null) continue;
      final transformed = await _cipherSolver.transformStreamUrl(
        videoId: videoId,
        url: parsed,
      );
      directAudio.add({...f, 'url': transformed.toString()});
    }
    if (directAudio.isNotEmpty) {
      return _selectBestAudioStream(
        directAudio,
        preferred: preferred,
        headers: streamHeaders,
      );
    }

    // Decipher signatureCipher / cipher formats (Metrolist-style)
    final cipheredAudio = <Map<String, dynamic>>[];
    for (final f in [
      ...adaptive,
      ...legacy,
    ].whereType<Map<String, dynamic>>()) {
      final cipher = (f['signatureCipher'] ?? f['cipher'])?.toString() ?? '';
      if (cipher.isEmpty) continue;
      final mime = (f['mimeType'] ?? '').toString();
      if (adaptive.contains(f) && !mime.startsWith('audio/')) continue;
      final deciphered = await _cipherSolver.decipherFormatUrl(
        videoId: videoId,
        signatureCipher: cipher,
      );
      if (deciphered != null) {
        cipheredAudio.add({...f, 'url': deciphered.toString()});
      }
    }
    if (cipheredAudio.isNotEmpty) {
      return _selectBestAudioStream(
        cipheredAudio,
        preferred: preferred,
        headers: streamHeaders,
      );
    }

    final muxedWithDirectUrl = legacy
        .whereType<Map<String, dynamic>>()
        .where((f) => (f['url']?.toString() ?? '').isNotEmpty)
        .toList(growable: false);
    if (muxedWithDirectUrl.isNotEmpty) {
      return _selectBestAudioStream(
        muxedWithDirectUrl,
        preferred: preferred,
        headers: streamHeaders,
      );
    }

    final hlsUrl = streamingData?['hlsManifestUrl']?.toString() ?? '';
    if (hlsUrl.isNotEmpty) {
      final hlsUri = Uri.tryParse(hlsUrl);
      if (hlsUri != null) {
        return ResolvedStream(
          url: hlsUri,
          codec: 'hls',
          bitrateKbps: 128,
          isLive: true,
          headers: streamHeaders,
        );
      }
    }
    return null;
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
    var trimmed = raw.trim();
    for (final prefix in const ['ytm:', 'youtube:', 'yt:']) {
      if (trimmed.startsWith(prefix)) {
        trimmed = trimmed.substring(prefix.length).trim();
        break;
      }
    }
    if (trimmed.contains('youtu.be/')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.last.trim();
      }
    }
    if (trimmed.contains('v=')) {
      final uri = Uri.tryParse(trimmed);
      final v = uri?.queryParameters['v'];
      if (v != null && v.isNotEmpty) return v.trim();
    }
    if (trimmed.startsWith('/watch/')) {
      return trimmed.substring('/watch/'.length).split('?').first.trim();
    }
    return trimmed;
  }
}
