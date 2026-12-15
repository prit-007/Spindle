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

  factory PluginConfigField.fromJson(Map<String, dynamic> json) {
    final key = json['key']?.toString().trim() ?? '';
    final label = json['label']?.toString() ?? key;
    final rawType = json['type']?.toString().toLowerCase() ?? 'text';
    final PluginFieldType type;
    if (json['secret'] == true) {
      type = PluginFieldType.secret;
    } else {
      type = switch (rawType) {
        'url' || 'uri' => PluginFieldType.url,
        'secret' || 'password' => PluginFieldType.secret,
        'toggle' || 'boolean' || 'bool' || 'switch' => PluginFieldType.toggle,
        'select' || 'enum' || 'dropdown' || 'choice' => PluginFieldType.select,
        _ => PluginFieldType.text,
      };
    }
    final defaultValue =
        (json['defaultValue'] ?? json['default'] ?? json['value'])?.toString();
    return PluginConfigField(
      key: key,
      label: label,
      type: type,
      required: json['required'] == true,
      defaultValue: defaultValue,
      hint: (json['hint'] ?? json['description'])?.toString(),
      options: switch (json['options']) {
        final List<dynamic> options => [
          for (final option in options) option.toString(),
        ],
        _ => const [],
      },
    );
  }

  final String key;
  final String label;
  final PluginFieldType type;
  final bool required;
  final String? defaultValue;
  final String? hint;
  final List<String> options;

  Map<String, dynamic> toJson() => {
    'key': key,
    'label': label,
    'type': type.name,
    if (required) 'required': true,
    if (defaultValue != null) 'defaultValue': defaultValue,
    if (hint != null) 'hint': hint,
    if (options.isNotEmpty) 'options': options,
  };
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

  /// Builds a manifest from a native or Mornye `.sflx` JSON object.
  ///
  /// Tolerates the several shapes shipped in the wild without unsafe casts:
  /// - `capabilities` may be a list **or** an object (Mornye).
  /// - Mornye declares capabilities under `type` using snake_case ids.
  /// - `permissions` may be a `{network: [...]}` object (Mornye) **or** a list.
  /// - settings/config schema may be declared under `settings`.
  /// - `displayName`/`display_name` is the human title while `name` is the id.
  factory PluginManifest.fromJson(
    Map<String, dynamic> json, {
    String defaultAuthor = 'External',
    bool isExternal = true,
  }) {
    final explicitId = (json['id'] ?? json['packageName'] ?? json['slug'])
        ?.toString()
        .trim();
    final displayName =
        (json['displayName'] ?? json['display_name'] ?? json['title'])
            ?.toString()
            .trim();
    final rawName = json['name']?.toString().trim();
    final hasExplicitId = explicitId != null && explicitId.isNotEmpty;
    final hasDisplayName = displayName != null && displayName.isNotEmpty;

    // Mornye uses `name` as the stable id and `displayName` as the title.
    // Native manifests without a displayName use `name` as the title, so derive
    // an `ext.`-prefixed id to avoid collisions with built-in plugin ids.
    final String id;
    final String name;
    if (hasExplicitId) {
      id = explicitId;
      name = hasDisplayName
          ? displayName
          : (rawName == null || rawName.isEmpty ? explicitId : rawName);
    } else if (hasDisplayName && rawName != null && rawName.isNotEmpty) {
      id = rawName;
      name = displayName;
    } else {
      final title = (rawName ?? displayName ?? '').trim();
      id = 'ext.${_slugify(title.isEmpty ? 'plugin' : title)}';
      name = title.isEmpty ? id : title;
    }

    final capabilities = <PluginCapability>{};
    _collectCapabilities(json['type'], capabilities);
    _collectCapabilities(json['capabilities'], capabilities);
    if (capabilities.isEmpty) {
      capabilities.addAll(const {
        PluginCapability.metadataProvider,
        PluginCapability.audioSource,
      });
    }

    final allowedDomains = <String>{};
    final permissions = json['permissions'];
    if (permissions is Map) {
      _collectDomains(permissions['network'], allowedDomains);
      _collectDomains(permissions['domains'], allowedDomains);
      _collectDomains(permissions['allowedDomains'], allowedDomains);
    } else {
      _collectDomains(permissions, allowedDomains);
    }
    _collectDomains(json['allowedDomains'], allowedDomains);
    _collectDomains(json['domains'], allowedDomains);

    final rawSchema = json['configSchema'] ?? json['settings'];
    final configSchema = <PluginConfigField>[
      if (rawSchema is Iterable)
        for (final field in rawSchema)
          if (field is Map)
            PluginConfigField.fromJson(Map<String, dynamic>.from(field)),
    ];

    final version = (json['version'] ?? '0.1.0').toString().trim();
    final author = json['author']?.toString() ?? defaultAuthor;
    final external = json['isExternal'] is bool
        ? json['isExternal'] as bool
        : isExternal;

    return PluginManifest(
      id: id,
      name: name,
      version: version.isEmpty ? '0.1.0' : version,
      author: author,
      isExternal: external,
      capabilities: capabilities,
      allowedDomains: allowedDomains,
      configSchema: configSchema,
    );
  }

  /// Serializes this manifest so it can be persisted and re-hydrated on boot.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'author': author,
    'isExternal': isExternal,
    'capabilities': [for (final capability in capabilities) capability.name],
    'allowedDomains': allowedDomains.toList(),
    'configSchema': [for (final field in configSchema) field.toJson()],
  };

  static String _slugify(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  static void _collectCapabilities(Object? raw, Set<PluginCapability> into) {
    if (raw is! Iterable) {
      return;
    }
    for (final entry in raw) {
      final capability = _capabilityFromName(entry.toString());
      if (capability != null) {
        into.add(capability);
      }
    }
  }

  static PluginCapability? _capabilityFromName(String raw) {
    final normalized = raw.trim().toLowerCase().replaceAll('-', '_');
    return switch (normalized) {
      'metadata_provider' ||
      'metadataprovider' ||
      'metadata' ||
      'search' => PluginCapability.metadataProvider,
      'download_provider' ||
      'audio_source' ||
      'audiosource' ||
      'stream_provider' ||
      'audio' ||
      'stream' => PluginCapability.audioSource,
      'lyrics_provider' ||
      'lyricsprovider' ||
      'lyrics' => PluginCapability.lyricsProvider,
      'chart_provider' ||
      'chartprovider' ||
      'charts' ||
      'home_feed' ||
      'feed' => PluginCapability.chartProvider,
      'search_suggestions' ||
      'searchsuggestions' ||
      'suggestions' => PluginCapability.searchSuggestionProvider,
      'content_importer' ||
      'contentimporter' ||
      'import' => PluginCapability.contentImporter,
      'live_stream' ||
      'livestream' ||
      'radio' => PluginCapability.liveStreamProvider,
      'scrobbler' || 'scrobble' => PluginCapability.scrobbler,
      'contentresolver' => PluginCapability.contentResolver,
      _ =>
        PluginCapability.values
            .where((value) => value.name.toLowerCase() == normalized)
            .firstOrNull,
    };
  }

  static void _collectDomains(Object? raw, Set<String> into) {
    if (raw is! Iterable) {
      return;
    }
    for (final entry in raw) {
      final domain = entry
          .toString()
          .trim()
          .toLowerCase()
          .replaceFirst(RegExp(r'^\*\.'), '')
          .replaceFirst(RegExp(r'^https?://'), '')
          .split('/')
          .first;
      if (domain.isNotEmpty) {
        into.add(domain);
      }
    }
  }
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
