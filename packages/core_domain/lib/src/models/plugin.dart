import 'playback.dart';

/// Capabilities a source plugin may declare.
enum PluginCapability {
  /// Resolve search results to playable streams.
  contentResolver,

  /// Provide charts or feeds.
  chartProvider,

  /// Provide lyrics.
  lyricsProvider,

  /// Provide search suggestions.
  searchSuggestionProvider,

  /// Import external playlists or libraries.
  contentImporter,
}

/// Declared metadata and permissions for a source plugin.
final class PluginManifest {
  /// Creates a manifest.
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.capabilities,
    this.allowedDomains = const {},
  });

  /// Stable plugin id.
  final String id;

  /// Display name.
  final String name;

  /// Semantic version string.
  final String version;

  /// Declared capabilities.
  final Set<PluginCapability> capabilities;

  /// HTTP/cookie domains the plugin may access.
  final Set<String> allowedDomains;
}

/// A resolved playable stream.
final class ResolvedStream {
  /// Creates a resolved stream.
  const ResolvedStream({
    required this.url,
    this.headers = const {},
    this.expiresAt,
    this.quality = AudioQuality.high,
  });

  /// Stream URL.
  final Uri url;

  /// Optional request headers (e.g. auth).
  final Map<String, String> headers;

  /// Expiry, for tokenized URLs.
  final DateTime? expiresAt;

  /// Resolved quality.
  final AudioQuality quality;
}
