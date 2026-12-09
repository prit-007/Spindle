import '../models/lyrics.dart';
import '../models/playback.dart';
import '../models/plugin.dart';
import '../models/track.dart';

/// A source plugin: local files, OpenSubsonic, WebDAV, or an external sandbox.
abstract interface class MusicProviderPlugin {
  /// Declared identity, capabilities, and allowed domains.
  PluginManifest get manifest;

  /// Search for tracks.
  Future<List<Track>> searchTracks(String query, {int limit = 25});

  /// Resolve a provider track id to a playable stream.
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  });

  /// Fetch lyrics for [track], when the plugin supports it.
  Future<LyricsPayload?> fetchLyrics(Track track);

  /// Fetch a chart or feed, when the plugin supports it.
  Future<List<Track>> fetchChartOrFeed(String feedId);
}
