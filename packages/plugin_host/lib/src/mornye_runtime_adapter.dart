import 'dart:async';

import 'package:core_domain/core_domain.dart';

import 'sandbox_http_bridge.dart';

/// Host globals injected into a Mornye JavaScript extension:
/// `http.get`, `storage.get/set`, `atob/btoa`-style helpers and `URL`.
///
/// Every `httpGet` is routed through [SandboxHttpBridge], so a request to a
/// host outside the manifest's `permissions.network` allowlist throws a
/// [PluginSecurityException] before any socket is opened.
final class MornyeHostServices {
  MornyeHostServices({
    required this.httpBridge,
    Map<String, String> initialStorage = const {},
  }) : _storage = Map<String, String>.of(initialStorage);

  final SandboxHttpBridge httpBridge;
  final Map<String, String> _storage;

  /// Domain-checked HTTP GET exposed to JS as `http.get`.
  Future<String> httpGet(
    String url, {
    Map<String, String> headers = const {},
  }) => httpBridge.get(url, headers: headers);

  /// Reads a value from the plugin-scoped key/value store.
  String? storageGet(String key) => _storage[key];

  /// Writes a value to the plugin-scoped key/value store.
  Future<void> storageSet(String key, String value) async {
    _storage[key] = value;
  }

  /// Snapshot of the plugin-scoped storage for persistence.
  Map<String, String> get storage => Map<String, String>.unmodifiable(_storage);
}

/// Minimal JS engine surface the adapter drives.
///
/// Implementations wrap the concrete sandbox (QuickJS-NG, `flutter_js`,
/// WASM, ...). The adapter itself stays pure Dart and fully unit-testable.
abstract interface class MornyeJsEngine {
  /// Evaluates [source], installs [host] globals, and captures the object
  /// passed to the global `registerExtension(...)` call.
  Future<void> load(String source, MornyeHostServices host);

  /// Invokes a registered hook (e.g. `search`, `getStreamUrl`, `download`).
  Future<Object?> invoke(String hook, List<Object?> args);

  /// Releases the engine and any worker/isolate.
  Future<void> dispose();
}

/// Runs a Mornye `.sflx` JavaScript extension behind a capability-gated
/// [MusicProviderPlugin] facade with domain-checked host services.
///
/// Hooks are invoked lazily on first use. Returned maps are normalized into
/// domain [Track]s and [ResolvedStream]s without unsafe casts.
final class MornyeExtensionRuntime implements MusicProviderPlugin {
  MornyeExtensionRuntime({
    required this.manifest,
    required this.scriptSource,
    required this.engine,
    required SandboxHttpBridge httpBridge,
    Map<String, String> initialStorage = const {},
  }) : _host = MornyeHostServices(
         httpBridge: httpBridge,
         initialStorage: initialStorage,
       );

  @override
  final PluginManifest manifest;

  /// Raw `index.js` source for the extension.
  final String scriptSource;

  /// The JS engine that evaluates [scriptSource].
  final MornyeJsEngine engine;
  final MornyeHostServices _host;
  Future<void>? _loading;

  /// Evaluates the extension exactly once.
  Future<void> load() => _loading ??= engine.load(scriptSource, _host);

  /// Host services (for wiring persistent storage after load).
  MornyeHostServices get host => _host;

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    await load();
    final raw = await _invokeAny(
      const ['search', 'customSearch'],
      [query, limit],
    );
    return _tracksFrom(raw);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    await load();
    final raw = await _invokeAny(
      const ['getStreamUrl', 'resolveStream', 'download'],
      [providerTrackId, preferred.name],
    );
    final streams = _streamsFrom(raw);
    if (streams.isEmpty) {
      throw TrackNotFoundException(
        'Extension "${manifest.id}" did not return a stream for '
        '"$providerTrackId".',
      );
    }
    return _pickBestStream(streams, preferred);
  }

  /// Resolves a download stream for [providerTrackId], preferring dedicated
  /// download hooks (`getDownloadUrl`, `download`) before streaming hooks, and
  /// selecting the variant matching [preferred].
  Future<ResolvedStream> resolveDownloadStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    await load();
    final raw = await _invokeAny(
      const ['getDownloadUrl', 'download', 'getStreamUrl', 'resolveStream'],
      [providerTrackId, preferred.name],
    );
    final streams = _streamsFrom(raw);
    if (streams.isEmpty) {
      throw TrackNotFoundException(
        'Extension "${manifest.id}" did not return a download stream for '
        '"$providerTrackId".',
      );
    }
    return _pickBestStream(streams, preferred);
  }

  /// Lists all stream/quality variants provided by the extension for
  /// [providerTrackId].
  Future<List<ResolvedStream>> listAvailableStreams(
    String providerTrackId,
  ) async {
    await load();
    final raw = await _invokeAny(
      const [
        'getQualities',
        'getStreamOptions',
        'getFormats',
        'getDownloadUrl',
        'download',
        'getStreamUrl',
        'resolveStream',
      ],
      [providerTrackId],
    );
    return _streamsFrom(raw);
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async {
    await load();
    final raw = await _invokeAny(
      const ['getLyrics', 'lyrics'],
      [_trackToMap(track)],
    );
    return _lyricsFrom(raw);
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    await load();
    final raw = await _invokeAny(
      const ['getHomeFeed', 'getChart', 'getFeed'],
      [feedId],
    );
    return _tracksFrom(raw);
  }

  /// Releases the underlying JS engine.
  Future<void> dispose() => engine.dispose();

  Future<Object?> _invokeAny(List<String> hooks, List<Object?> args) async {
    for (final hook in hooks) {
      final result = await engine.invoke(hook, args);
      if (result != null) {
        return result;
      }
    }
    return null;
  }

  List<Track> _tracksFrom(Object? raw) {
    final Iterable<dynamic> entries;
    if (raw is List) {
      entries = raw;
    } else if (raw is Map && raw['tracks'] is List) {
      entries = raw['tracks'] as List;
    } else if (raw is Map && raw['items'] is List) {
      entries = raw['items'] as List;
    } else {
      entries = const [];
    }
    return [
      for (final entry in entries)
        if (entry is Map) _trackFrom(Map<String, dynamic>.from(entry)),
    ];
  }

  Track _trackFrom(Map<String, dynamic> map) {
    final id = (map['id'] ?? map['trackId'] ?? map['url'] ?? '').toString();
    final artwork = (map['artworkUrl'] ?? map['artwork'] ?? map['coverArt'])
        ?.toString();
    return Track(
      id: id,
      sourceId: map['sourceId']?.toString() ?? manifest.id,
      title: (map['title'] ?? map['name'] ?? 'Unknown Title').toString(),
      artist: (map['artist'] ?? map['artists'] ?? 'Unknown Artist').toString(),
      album: map['album']?.toString(),
      duration: _durationFrom(map),
      format: (map['format'] ?? map['codec'])?.toString(),
      bitrate:
          (map['bitrate'] as num?)?.round() ??
          (map['bitrateKbps'] as num?)?.round(),
      sampleRate:
          (map['sampleRate'] as num?)?.round() ??
          (map['sampleRateHz'] as num?)?.round(),
      isrc: map['isrc']?.toString(),
      isExplicit: map['explicit'] == true || map['isExplicit'] == true,
      artworkUri: artwork == null || artwork.isEmpty
          ? null
          : Uri.tryParse(artwork),
    );
  }

  static Duration _durationFrom(Map<String, dynamic> map) {
    final millis = map['durationMs'];
    if (millis is num) {
      return Duration(milliseconds: millis.round());
    }
    final seconds = map['duration'] ?? map['durationSeconds'];
    if (seconds is num) {
      return Duration(milliseconds: (seconds * 1000).round());
    }
    return Duration.zero;
  }

  List<ResolvedStream> _streamsFrom(Object? raw) {
    if (raw is List) {
      return [for (final item in raw) ?_streamFrom(item)];
    }
    if (raw is Map) {
      final list =
          raw['streams'] ??
          raw['formats'] ??
          raw['qualities'] ??
          raw['options'];
      if (list is List) {
        final parsed = [for (final item in list) ?_streamFrom(item)];
        if (parsed.isNotEmpty) return parsed;
      }
    }
    final single = _streamFrom(raw);
    return single == null ? const [] : [single];
  }

  static ResolvedStream _pickBestStream(
    List<ResolvedStream> streams,
    AudioQuality preferred,
  ) {
    for (final s in streams) {
      if (s.quality == preferred) return s;
    }
    final sorted = List<ResolvedStream>.of(streams)
      ..sort((a, b) {
        final qCmp = a.quality.index.compareTo(b.quality.index);
        if (qCmp != 0) return qCmp;
        return (a.bitrateKbps ?? 0).compareTo(b.bitrateKbps ?? 0);
      });
    return switch (preferred) {
      AudioQuality.low => sorted.first,
      AudioQuality.medium =>
        sorted[(sorted.length / 2).floor().clamp(0, sorted.length - 1)],
      AudioQuality.high || AudioQuality.lossless => sorted.last,
    };
  }

  ResolvedStream? _streamFrom(Object? raw) {
    final Map<String, dynamic> map;
    if (raw is Map) {
      map = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.isNotEmpty) {
      map = {'url': raw};
    } else {
      return null;
    }
    final rawUrl = (map['url'] ?? map['streamUrl'] ?? map['uri'])?.toString();
    final uri = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme) {
      return null;
    }
    final rawHeaders = map['headers'];
    final codec = (map['codec'] ?? map['format'])?.toString();
    final bitrateKbps =
        (map['bitrate'] as num?)?.round() ??
        (map['bitrateKbps'] as num?)?.round();
    return ResolvedStream(
      url: uri,
      protocol: _protocolFrom(map['protocol'] ?? map['type']),
      quality: _qualityFrom(
        map['quality'],
        bitrateKbps: bitrateKbps,
        codec: codec,
      ),
      headers: rawHeaders is Map
          ? {
              for (final entry in rawHeaders.entries)
                entry.key.toString(): entry.value.toString(),
            }
          : const {},
      codec: codec,
      bitrateKbps: bitrateKbps,
      sampleRateHz:
          (map['sampleRate'] as num?)?.round() ??
          (map['sampleRateHz'] as num?)?.round(),
      isLive: map['isLive'] == true,
      expiresAt: _expiryFrom(map),
    );
  }

  static AudioQuality _qualityFrom(
    Object? raw, {
    int? bitrateKbps,
    String? codec,
  }) {
    final text = raw?.toString().trim().toLowerCase() ?? '';
    if (text == 'lossless' ||
        text == 'flac' ||
        text == 'hires' ||
        text == 'hi-res' ||
        text == 'master') {
      return AudioQuality.lossless;
    }
    if (text == 'high' || text == '320' || text == '320kbps') {
      return AudioQuality.high;
    }
    if (text == 'medium' || text == 'med' || text == 'normal') {
      return AudioQuality.medium;
    }
    if (text == 'low') {
      return AudioQuality.low;
    }
    final lowerCodec = codec?.toLowerCase() ?? '';
    if (lowerCodec == 'flac' || lowerCodec == 'alac' || lowerCodec == 'wav') {
      return AudioQuality.lossless;
    }
    if (bitrateKbps != null) {
      if (bitrateKbps >= 700) return AudioQuality.lossless;
      if (bitrateKbps >= 256) return AudioQuality.high;
      if (bitrateKbps >= 128) return AudioQuality.medium;
      return AudioQuality.low;
    }
    return AudioQuality.high;
  }

  static StreamProtocol _protocolFrom(Object? raw) {
    switch (raw?.toString().toLowerCase()) {
      case 'hls' || 'm3u8':
        return StreamProtocol.hls;
      case 'dash' || 'mpd':
        return StreamProtocol.dash;
      case 'icecast' || 'radio':
        return StreamProtocol.icecast;
      default:
        return StreamProtocol.progressive;
    }
  }

  static DateTime? _expiryFrom(Map<String, dynamic> map) {
    final raw = map['expiresAt'] ?? map['expires_at'];
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.round());
    }
    if (raw is String) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  LyricsPayload? _lyricsFrom(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final plain = (raw['plainLyrics'] ?? raw['plain'] ?? raw['lyrics'])
        ?.toString();
    final synced = (raw['syncedLyrics'] ?? raw['synced'])?.toString();
    final lines = <LyricLine>[];
    if (synced != null) {
      for (final line in synced.split('\n')) {
        final match = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\](.*)').firstMatch(line);
        if (match == null) {
          continue;
        }
        final minutes = int.parse(match.group(1)!);
        final seconds = double.parse(match.group(2)!);
        lines.add(
          LyricLine(
            start: Duration(
              milliseconds: (minutes * 60 * 1000 + seconds * 1000).round(),
            ),
            text: match.group(3)!.trim(),
          ),
        );
      }
    }
    if (lines.isEmpty && (plain == null || plain.isEmpty)) {
      return null;
    }
    return LyricsPayload(lines: lines, plainText: plain, source: manifest.id);
  }

  static Map<String, dynamic> _trackToMap(Track track) => {
    'id': track.id,
    'title': track.title,
    'artist': track.artist,
    if (track.album != null) 'album': track.album,
    'durationMs': track.duration.inMilliseconds,
  };
}
