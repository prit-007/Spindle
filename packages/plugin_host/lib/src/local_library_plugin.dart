import 'package:core_domain/core_domain.dart';

/// Built-in [MusicProviderPlugin] backed by the local [LibraryRepository].
class LocalLibraryPlugin implements MusicProviderPlugin {
  LocalLibraryPlugin({required LibraryRepository libraryRepository})
      : _library = libraryRepository;

  final LibraryRepository _library;

  @override
  final PluginManifest manifest = const PluginManifest(
    id: 'local',
    name: 'Local Library',
    version: '1.0.0',
    capabilities: {
      PluginCapability.contentResolver,
      PluginCapability.chartProvider,
    },
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      final all = await _library.allTracks();
      return all.take(limit).toList(growable: false);
    }
    return _library.search(trimmed, limit: limit);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final all = await _library.allTracks();
    Track? track;
    for (final t in all) {
      if (t.id == providerTrackId) {
        track = t;
        break;
      }
    }
    if (track == null || track.uri == null) {
      throw StateError('Local track "$providerTrackId" has no uri.');
    }
    return ResolvedStream(
      url: track.uri!,
      quality: preferred,
    );
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    final all = await _library.allTracks();
    return all.take(50).toList(growable: false);
  }
}
