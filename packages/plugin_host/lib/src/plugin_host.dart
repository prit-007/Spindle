import 'dart:async';
import 'dart:developer' as developer;

import 'package:core_domain/core_domain.dart';
import 'package:plugin_host/src/mornye_runtime_adapter.dart';
import 'package:plugin_host/src/plugin_health_counter.dart';

/// Plugin_host is a pure-Dart package (no Flutter/app_ui dependency), so
/// warnings are emitted via `dart:developer` and surface in the attached
/// observatory; user-visible health is tracked by [PluginHealthCounter].
void _logWarning(String message) {
  developer.log(message, name: 'plugin_host', level: 900); // WARNING
}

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
    PluginHealthCounter? healthCounter,
  }) : healthCounter = healthCounter ?? PluginHealthCounter();

  final Duration callTimeout;
  final PluginHealthCounter healthCounter;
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
    try {
      final resolved = await _runWithTimeout(
        pluginId,
        () => entry.plugin.resolveStream(providerTrackId, preferred: preferred),
      );
      healthCounter.recordSuccess(pluginId);
      return resolved;
    } catch (error) {
      healthCounter.recordFailure(
        pluginId,
        category: PlaybackRecoveryPolicy.categorize(error),
      );
      rethrow;
    }
  }

  Future<LyricsPayload?> fetchLyrics(String pluginId, Track track) async {
    final plugin = _requirePlugin(pluginId, PluginCapability.lyricsProvider);
    return _runWithTimeout(pluginId, () => plugin.fetchLyrics(track));
  }

  Future<List<Track>> fetchChartOrFeed(String pluginId, String feedId) async {
    final plugin = _requirePlugin(pluginId, PluginCapability.chartProvider);
    return _runWithTimeout(pluginId, () => plugin.fetchChartOrFeed(feedId));
  }

  Future<List<Track>> searchAll(String query, {int limitPerPlugin = 15}) async {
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
      } catch (error) {
        // One failing plugin must not abort searches across healthy plugins,
        // but the failure is recorded and logged for the Logs page.
        healthCounter.recordFailure(
          entry.plugin.manifest.id,
          category: PlaybackRecoveryPolicy.categorize(error),
        );
        _logWarning(
          'searchAll: plugin "${entry.plugin.manifest.id}" failed: $error',
        );
      }
    }
    return results;
  }

  /// Lists all stream/quality variants exposed by [track]'s originating plugin.
  ///
  /// For [MornyeExtensionRuntime] plugins, invokes `listAvailableStreams` so
  /// all qualities offered by the extension (`low`, `medium`, `high`,
  /// `lossless`, etc.) are surfaced. Other plugins fall back to resolving the
  /// default high-quality stream.
  Future<List<ResolvedStream>> listStreamsForTrack(Track track) async {
    final primary = _plugins[track.sourceId];
    if (primary != null &&
        primary.enabled &&
        _canResolveAudio(primary.plugin.manifest)) {
      final plugin = primary.plugin;
      if (plugin is MornyeExtensionRuntime) {
        final streams = await _runWithTimeout(
          plugin.manifest.id,
          () => plugin.listAvailableStreams(track.id),
        );
        if (streams.isNotEmpty) return streams;
      }
    }
    return [await resolveWithFailover(track, preferred: AudioQuality.high)];
  }

  /// Resolves a download stream for [track] at [preferred] quality, preferring
  /// dedicated download hooks on [MornyeExtensionRuntime] plugins before
  /// streaming hooks and Smart Replace failover.
  Future<ResolvedStream> resolveDownloadWithFailover(
    Track track, {
    AudioQuality preferred = AudioQuality.high,
    bool smartReplaceEnabled = true,
    RecoveryBudget? budget,
  }) => resolveWithFailover(
    track,
    preferred: preferred,
    smartReplaceEnabled: smartReplaceEnabled,
    budget: budget,
    preferDownloadHook: true,
  );

  /// Resolves [track] from its originating `sourceId`, and if that fails
  /// (when [smartReplaceEnabled] is true), searches other enabled
  /// `contentResolver` plugins for a matching title, artist, and duration
  /// within ±5 seconds.
  Future<ResolvedStream> resolveWithFailover(
    Track track, {
    AudioQuality preferred = AudioQuality.high,
    bool smartReplaceEnabled = true,
    RecoveryBudget? budget,
    bool preferDownloadHook = false,
  }) async {
    final stopwatch = Stopwatch()..start();
    var currentBudget =
        budget ??
        RecoveryBudget(
          maxRequests: (_plugins.length * 2).clamp(4, 24),
          maxAttempts: (_plugins.length + 2).clamp(3, 12),
        );

    Future<ResolvedStream> resolvePlugin(
      MusicProviderPlugin plugin,
      String id,
    ) {
      if (preferDownloadHook && plugin is MornyeExtensionRuntime) {
        return plugin.resolveDownloadStream(id, preferred: preferred);
      }
      return plugin.resolveStream(id, preferred: preferred);
    }

    final primary = _plugins[track.sourceId];
    if (primary != null &&
        primary.enabled &&
        _canResolveAudio(primary.plugin.manifest)) {
      final primaryId = primary.plugin.manifest.id;
      while (!currentBudget.isExhausted) {
        try {
          currentBudget = currentBudget.recordRequest(
            elapsed: stopwatch.elapsed,
          );
          final resolved = await _runWithTimeout(
            primaryId,
            () => resolvePlugin(primary.plugin, track.id),
          );
          healthCounter.recordSuccess(primaryId);
          return resolved;
        } catch (error) {
          final category = PlaybackRecoveryPolicy.categorize(error);
          healthCounter.recordFailure(primaryId, category: category);
          final action = PlaybackRecoveryPolicy.decide(category, currentBudget);
          currentBudget = currentBudget.recordAttempt(
            elapsed: stopwatch.elapsed,
          );
          if (action == RecoveryAction.refreshUrl) {
            currentBudget = currentBudget.recordUrlRefresh(
              elapsed: stopwatch.elapsed,
            );
            continue;
          }
          if (action == RecoveryAction.retrySameSource &&
              !currentBudget.isExhausted) {
            continue;
          }
          if (!smartReplaceEnabled) rethrow;
          break;
        }
      }
    } else if (!smartReplaceEnabled) {
      throw PluginSecurityException(
        'No enabled audioSource plugin for sourceId "${track.sourceId}".',
      );
    }

    if (currentBudget.isExhausted) {
      throw PluginSecurityException(
        'Recovery budget exhausted for "${track.title}" by ${track.artist}.',
      );
    }

    final normalizedTitle = _normalizeTitle(track.title);
    final normalizedArtist = track.artist.trim().toLowerCase();
    final query = '${_stripParentheticals(track.title)} ${track.artist}'.trim();

    for (final entry in _orderedEntries) {
      if (currentBudget.isExhausted) break;
      if (!entry.enabled) continue;
      if (entry.plugin.manifest.id == track.sourceId) continue;
      if (!_canResolveAudio(entry.plugin.manifest)) {
        continue;
      }
      final fallbackId = entry.plugin.manifest.id;
      try {
        currentBudget = currentBudget.recordRequest(elapsed: stopwatch.elapsed);
        final candidates = await _runWithTimeout(
          fallbackId,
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
        final resolved = await _runWithTimeout(
          fallbackId,
          () => resolvePlugin(entry.plugin, match.id),
        );
        healthCounter.recordSuccess(fallbackId);
        return resolved;
      } catch (error) {
        healthCounter.recordFailure(
          fallbackId,
          category: PlaybackRecoveryPolicy.categorize(error),
        );
        currentBudget = currentBudget.recordAttempt(elapsed: stopwatch.elapsed);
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
    final artistTokens = normalizedArtist
        .split(RegExp(r'\s*(?:,|&|\bfeat\.?|\bft\.?|\bx\b)\s*'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    for (final candidate in candidates) {
      final candidateTitle = _normalizeTitle(candidate.title);
      final candidateArtist = candidate.artist.trim().toLowerCase();
      final titleMatches =
          candidateTitle == normalizedTitle ||
          candidateTitle.contains(normalizedTitle) ||
          normalizedTitle.contains(candidateTitle);
      final artistMatches =
          candidateArtist == normalizedArtist ||
          candidateArtist.contains(normalizedArtist) ||
          normalizedArtist.contains(candidateArtist) ||
          artistTokens.any((tok) => candidateArtist.contains(tok));
      final durationOk =
          targetDuration <= Duration.zero ||
          candidate.duration <= Duration.zero ||
          (candidate.duration.inSeconds - targetDuration.inSeconds).abs() <= 5;
      if (titleMatches && artistMatches && durationOk) {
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
