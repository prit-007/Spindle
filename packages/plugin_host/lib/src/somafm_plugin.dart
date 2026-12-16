import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'no_lyrics_plugin_mixin.dart';
import 'plugin_security.dart';

/// SomaFM ad-free listener-supported internet radio [MusicProviderPlugin].
class SomaFmPlugin with NoLyricsPluginMixin implements MusicProviderPlugin {
  SomaFmPlugin({AllowlistedHttpClient? httpClient})
    : _http =
          httpClient ??
          AllowlistedHttpClient(
            allowedDomains: const {
              'api.somafm.com',
              'ice1.somafm.com',
              'ice2.somafm.com',
              'ice4.somafm.com',
              'ice6.somafm.com',
            },
          );

  final AllowlistedHttpClient _http;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'somafm',
    name: 'SomaFM Live Channels',
    version: '1.0.0',
    author: 'SomaFM',
    capabilities: {
      PluginCapability.liveStreamProvider,
      PluginCapability.chartProvider,
      PluginCapability.searchSuggestionProvider,
    },
    allowedDomains: {
      'api.somafm.com',
      'ice1.somafm.com',
      'ice2.somafm.com',
      'ice4.somafm.com',
      'ice6.somafm.com',
    },
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final url = Uri.https('api.somafm.com', '/channels.json');
    final response = await _http.get(url);
    if (response.statusCode != 200) {
      throw TrackNotFoundException(
        'SomaFM channels request failed: ${response.statusCode}',
      );
    }
    final all = parseChannelsJson(response.body, sourceId: manifest.id);
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return all.take(limit).toList(growable: false);
    }
    return all
        .where(
          (t) =>
              t.title.toLowerCase().contains(q) ||
              (t.genre?.toLowerCase().contains(q) ?? false) ||
              t.artist.toLowerCase().contains(q),
        )
        .take(limit)
        .toList(growable: false);
  }

  /// Parses SomaFM `channels.json` into live [Track] entries.
  static List<Track> parseChannelsJson(
    String body, {
    required String sourceId,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return const <Track>[];
    final channels = decoded['channels'];
    if (channels is! List) return const <Track>[];

    return channels
        .whereType<Map<String, dynamic>>()
        .map((ch) {
          final id = ch['id']?.toString().trim() ?? '';
          if (id.isEmpty) return null;
          final streamUrl = 'https://ice1.somafm.com/$id-128-mp3';
          final image =
              ch['largeimage']?.toString() ?? ch['image']?.toString();
          final genre = ch['genre']?.toString().trim() ?? '';
          final desc = ch['description']?.toString().trim() ?? '';
          return Track(
            id: streamUrl,
            sourceId: sourceId,
            title: ch['title']?.toString().trim() ?? id,
            artist: desc.isNotEmpty ? desc : 'SomaFM',
            genre: genre.isNotEmpty ? genre : null,
            format: 'MP3',
            bitrate: 128,
            uri: Uri.parse(streamUrl),
            artworkUri: (image != null && image.isNotEmpty)
                ? Uri.tryParse(image)
                : null,
            isLiveStream: true,
          );
        })
        .whereType<Track>()
        .toList(growable: false);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final parsed = Uri.tryParse(providerTrackId);
    if (parsed == null) {
      throw const TrackNotFoundException('Invalid SomaFM stream URL');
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
      searchTracks('', limit: 30);
}
