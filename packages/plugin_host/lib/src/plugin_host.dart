import 'dart:async';

import 'package:core_domain/core_domain.dart';

final class _PluginEntry {
  _PluginEntry(this.plugin, {this.enabled = true});

  final MusicProviderPlugin plugin;
  bool enabled;
}

/// Capability-gated host for [MusicProviderPlugin] instances with per-call
/// timeout budgets and Smart Replace cross-plugin stream failover.
class PluginHost {
  PluginHost({
    this.callTimeout = const Duration(seconds: 8),
  });

  final Duration callTimeout;
  final Map<String, _PluginEntry> _plugins = <String, _PluginEntry>{};
  final List<String> _priorityOrder = <String>[];

  /// Configures provider priority order for metadata search and Smart Replace audio failover.
  void setPriorityOrder(List<String> pluginIds) {
    _priorityOrder
      ..clear()
      ..addAll(pluginIds);
  }

  Iterable<_PluginEntry> get _orderedEntries sync* {
    final seen = <String>{};
    for (final id in _priorityOrder) {
      final entry = _plugins[id];
      if (entry != null && seen.add(id)) {
        yield entry;
      }
    }
    for (final entry in _plugins.entries) {
      if (seen.add(entry.key)) {
        yield entry.value;
      }
    }
  }

  static bool _canSearchMetadata(PluginManifest manifest) =>
      manifest.capabilities.contains(PluginCapability.contentResolver) ||
      manifest.capabilities.contains(PluginCapability.metadataProvider);

  static bool _canResolveAudio(PluginManifest manifest) =>
      manifest.capabilities.contains(PluginCapability.contentResolver) ||
      manifest.capabilities.contains(PluginCapability.audioSource);

  void register(MusicProviderPlugin plugin, {bool enabled = true}) {
    _plugins[plugin.manifest.id] = _PluginEntry(plugin, enabled: enabled);
  }

  void unregister(String pluginId) {
    _plugins.remove(pluginId);
  }

  bool isEnabled(String pluginId) => _plugins[pluginId]?.enabled ?? false;

  void setEnabled(String pluginId, bool enabled) {
    final entry = _plugins[pluginId];
    if (entry != null) {
      entry.enabled = enabled;
    }
  }

  List<({PluginManifest manifest, bool enabled})> get registeredPlugins => [
        for (final entry in _plugins.values)
          (manifest: entry.plugin.manifest, enabled: entry.enabled),
      ];

  Future<List<Track>> searchTracks(
    String pluginId,
    String query, {
    int limit = 25,
  }) async {
    final entry = _requireEnabledEntry(pluginId);
    if (!_canSearchMetadata(entry.plugin.manifest)) {
      throw PluginSecurityException(
        'Plugin "$pluginId" lacks metadata search capability.',
      );
    }
    return _runWithTimeout(
      pluginId,
      () => entry.plugin.searchTracks(query, limit: limit),
    );
  }

  Future<ResolvedStream> resolveStream(
    String pluginId,
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    final entry = _requireEnabledEntry(pluginId);
    if (!_canResolveAudio(entry.plugin.manifest)) {
      throw PluginSecurityException(
        'Plugin "$pluginId" lacks audio source resolution capability.',
      );
    }
    return _runWithTimeout(
      pluginId,
      () => entry.plugin.resolveStream(providerTrackId, preferred: preferred),
    );
  }

  Future<LyricsPayload?> fetchLyrics(String pluginId, Track track) async {
    final plugin = _requirePlugin(pluginId, PluginCapability.lyricsProvider);
    return _runWithTimeout(pluginId, () => plugin.fetchLyrics(track));
  }

  Future<List<Track>> fetchChartOrFeed(String pluginId, String feedId) async {
    final plugin = _requirePlugin(pluginId, PluginCapability.chartProvider);
    return _runWithTimeout(pluginId, () => plugin.fetchChartOrFeed(feedId));
  }

  Future<List<Track>> searchAll(
    String query, {
    int limitPerPlugin = 15,
  }) async {
    final results = <Track>[];
    for (final entry in _orderedEntries) {
      if (!entry.enabled) continue;
      if (!_canSearchMetadata(entry.plugin.manifest)) {
        continue;
      }
      try {
        final tracks = await _runWithTimeout(
          entry.plugin.manifest.id,
          () => entry.plugin.searchTracks(query, limit: limitPerPlugin),
        );
        results.addAll(tracks);
      } catch (_) {
        // One failing plugin must not abort searches across healthy plugins.
      }
    }
    return results;
  }

  /// Resolves [track] from its originating `sourceId`, and if that fails
  /// (when [smartReplaceEnabled] is true), searches other enabled
  /// `contentResolver` plugins for a matching title, artist, and duration
  /// within ±5 seconds.
  Future<ResolvedStream> resolveWithFailover(
    Track track, {
    AudioQuality preferred = AudioQuality.high,
    bool smartReplaceEnabled = true,
  }) async {
    final primary = _plugins[track.sourceId];
    if (primary != null &&
        primary.enabled &&
        _canResolveAudio(primary.plugin.manifest)) {
      try {
        return await _runWithTimeout(
          primary.plugin.manifest.id,
          () => primary.plugin.resolveStream(track.id, preferred: preferred),
        );
      } catch (_) {
        if (!smartReplaceEnabled) rethrow;
      }
    } else if (!smartReplaceEnabled) {
      throw PluginSecurityException(
        'No enabled audioSource plugin for sourceId "${track.sourceId}".',
      );
    }

    final normalizedTitle = _normalizeTitle(track.title);
    final normalizedArtist = track.artist.trim().toLowerCase();
    final query = '${_stripParentheticals(track.title)} ${track.artist}'.trim();

    for (final entry in _orderedEntries) {
      if (!entry.enabled) continue;
      if (entry.plugin.manifest.id == track.sourceId) continue;
      if (!_canResolveAudio(entry.plugin.manifest)) {
        continue;
      }
      try {
        final candidates = await _runWithTimeout(
          entry.plugin.manifest.id,
          () => entry.plugin.searchTracks(query, limit: 10),
        );
        final match = _findBestMatch(
          candidates,
          normalizedTitle: normalizedTitle,
          normalizedArtist: normalizedArtist,
          targetDuration: track.duration,
          targetIsrc: track.isrc,
        );
        if (match == null) continue;
        return await _runWithTimeout(
          entry.plugin.manifest.id,
          () => entry.plugin.resolveStream(match.id, preferred: preferred),
        );
      } catch (_) {
        continue;
      }
    }

    throw PluginSecurityException(
      'Smart Replace could not resolve "${track.title}" by ${track.artist}.',
    );
  }

  _PluginEntry _requireEnabledEntry(String pluginId) {
    final entry = _plugins[pluginId];
    if (entry == null) {
      throw PluginSecurityException('Plugin "$pluginId" is not registered.');
    }
    if (!entry.enabled) {
      throw PluginSecurityException('Plugin "$pluginId" is disabled.');
    }
    return entry;
  }

  MusicProviderPlugin _requirePlugin(
    String pluginId,
    PluginCapability capability,
  ) {
    final entry = _requireEnabledEntry(pluginId);
    if (!entry.plugin.manifest.capabilities.contains(capability)) {
      throw PluginSecurityException(
        'Plugin "$pluginId" lacks required capability ${capability.name}.',
      );
    }
    return entry.plugin;
  }

  Future<T> _runWithTimeout<T>(
    String pluginId,
    Future<T> Function() action,
  ) async {
    try {
      return await action().timeout(callTimeout);
    } on TimeoutException {
      throw PluginSecurityException(
        'Plugin "$pluginId" exceeded call timeout (${callTimeout.inMilliseconds}ms).',
      );
    }
  }

  Track? _findBestMatch(
    List<Track> candidates, {
    required String normalizedTitle,
    required String normalizedArtist,
    required Duration targetDuration,
    String? targetIsrc,
  }) {
    if (targetIsrc != null && targetIsrc.trim().isNotEmpty) {
      final cleanIsrc = targetIsrc.trim().toLowerCase();
      for (final candidate in candidates) {
        if (candidate.isrc?.trim().toLowerCase() == cleanIsrc) {
          return candidate;
        }
      }
    }
    for (final candidate in candidates) {
      final candidateTitle = _normalizeTitle(candidate.title);
      final candidateArtist = candidate.artist.trim().toLowerCase();
      final titleMatches = candidateTitle == normalizedTitle ||
          candidateTitle.contains(normalizedTitle) ||
          normalizedTitle.contains(candidateTitle);
      final artistMatches = candidateArtist == normalizedArtist ||
          candidateArtist.contains(normalizedArtist) ||
          normalizedArtist.contains(candidateArtist);
      final durationDiff =
          (candidate.duration.inSeconds - targetDuration.inSeconds).abs();
      if (titleMatches && artistMatches && durationDiff <= 5) {
        return candidate;
      }
    }
    return null;
  }

  static String _stripParentheticals(String value) {
    return value
        .replaceAll(RegExp(r'\s*[\(\[].*?[\)\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _normalizeTitle(String value) {
    return _stripParentheticals(value).toLowerCase();
  }
}
