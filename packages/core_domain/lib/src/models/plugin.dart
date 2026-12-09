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

  /// Stream infinite-duration live radio / ICY broadcasts.
  liveStreamProvider,

  /// Submit playback scrobbles to external services.
  scrobbler,

  /// Search tracks, albums, charts, and ISRCs without necessarily resolving audio.
  metadataProvider,

  /// Resolve playable audio stream URLs and HTTP headers.
  audioSource,
}

/// Input type for declarative [PluginConfigField] schemas.
enum PluginFieldType { text, url, secret, toggle, select }

/// Declarative configuration field rendered dynamically by the UI.
final class PluginConfigField {
  const PluginConfigField({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.defaultValue,
    this.hint,
    this.options = const [],
  });

  final String key;
  final String label;
  final PluginFieldType type;
  final bool required;
  final String? defaultValue;
  final String? hint;
  final List<String> options;
}

/// Connection/readiness health of an installed plugin.
enum PluginHealthStatus { connected, unconfigured, error, disabled }

/// External plugin repository descriptor.
final class PluginRepositoryEntry {
  const PluginRepositoryEntry({
    required this.id,
    required this.name,
    required this.url,
    this.syncedAt,
  });

  final String id;
  final String name;
  final Uri url;
  final DateTime? syncedAt;
}

/// Discoverable plugin entry inside a [PluginRepositoryEntry].
final class PluginCatalogItem {
  const PluginCatalogItem({
    required this.manifest,
    required this.description,
    this.installedVersion,
    this.downloadUrl,
    this.sha256,
  });

  final PluginManifest manifest;
  final String description;
  final String? installedVersion;
  final Uri? downloadUrl;
  final String? sha256;

  bool get isInstalled => installedVersion != null;
  bool get hasUpdate =>
      installedVersion != null && installedVersion != manifest.version;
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
    this.author = 'Core',
    this.isExternal = false,
    this.configSchema = const [],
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

  /// Plugin author / maintainer.
  final String author;

  /// Whether the plugin runs as an external sandboxed extension.
  final bool isExternal;

  /// Declarative configuration schema rendered by the Plugins UI.
  final List<PluginConfigField> configSchema;
}

/// Transport protocol of a [ResolvedStream].
enum StreamProtocol { progressive, hls, dash, icecast }

/// A resolved playable stream.
final class ResolvedStream {
  /// Creates a resolved stream.
  const ResolvedStream({
    required this.url,
    this.protocol = StreamProtocol.progressive,
    this.headers = const {},
    this.expiresAt,
    this.quality = AudioQuality.high,
    this.codec,
    this.bitrateKbps,
    this.sampleRateHz,
    this.isLive = false,
    this.mirrors = const [],
  });

  /// Stream URL.
  final Uri url;

  /// Alias for [url].
  Uri get uri => url;

  /// Transport protocol.
  final StreamProtocol protocol;

  /// Optional request headers (e.g. auth, Referer, User-Agent, Cookie).
  final Map<String, String> headers;

  /// Expiry, for tokenized URLs.
  final DateTime? expiresAt;

  /// Resolved quality.
  final AudioQuality quality;

  /// Codec identifier (e.g. `opus`, `aac`, `flac`, `mp3`).
  final String? codec;

  /// Bitrate in kbps, when known.
  final int? bitrateKbps;

  /// Sample rate in Hz, when known.
  final int? sampleRateHz;

  /// Whether this is a live continuous stream (disables duration/seekbar).
  final bool isLive;

  /// Backup CDN mirror URIs tried before cross-plugin Smart Replace.
  final List<Uri> mirrors;
}
