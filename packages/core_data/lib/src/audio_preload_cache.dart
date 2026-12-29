import 'dart:async';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// A pre-cached remote audio file (plus optional `.lrc` sidecar) ready for
/// instant playback or zero-redownload promotion into the local library.
final class PreloadedAudioEntry {
  const PreloadedAudioEntry({
    required this.trackId,
    required this.audioFile,
    required this.codec,
    this.lrcFile,
  });

  final String trackId;
  final File audioFile;
  final String codec;
  final File? lrcFile;
}

/// Wi-Fi-aware preloader for the next 1–2 queued online tracks.
///
/// Streams upcoming remote tracks to `cacheDir` on a `.part` temp file before
/// atomic rename, enforces a bounded byte budget, and lets [DownloadManager]
/// promote already-cached files straight into the Drift library.
final class AudioPreloadCache {
  AudioPreloadCache({
    required this.cacheDir,
    required this.resolveStream,
    this.shouldPreload,
    this.maxBytes = 256 * 1024 * 1024,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final Directory cacheDir;
  final Future<ResolvedStream> Function(Track track) resolveStream;
  final Future<bool> Function()? shouldPreload;
  final int maxBytes;
  final http.Client _client;
  final bool _ownsClient;

  final Map<String, PreloadedAudioEntry> _entries = {};
  final Set<String> _inFlight = {};
  bool _disposed = false;

  /// Returns a valid cached entry for [trackId] if its file still exists.
  PreloadedAudioEntry? cachedAudioFor(String trackId) {
    final entry = _entries[trackId];
    if (entry == null) return null;
    if (!entry.audioFile.existsSync() || entry.audioFile.lengthSync() <= 0) {
      _entries.remove(trackId);
      return null;
    }
    return entry;
  }

  /// Pre-caches up to [maxTracks] remote tracks from [upcoming].
  Future<void> preloadUpcoming(
    Iterable<Track> upcoming, {
    int maxTracks = 2,
    String? Function(Track track)? lrcForTrack,
  }) async {
    if (_disposed || maxTracks <= 0) return;
    if (shouldPreload != null && !(await shouldPreload!())) {
      return;
    }
    var count = 0;
    for (final track in upcoming) {
      if (_disposed || count >= maxTracks) break;
      if (track.sourceId == 'local' || track.isLiveStream) continue;
      if (cachedAudioFor(track.id) != null || _inFlight.contains(track.id)) {
        count++;
        continue;
      }
      _inFlight.add(track.id);
      try {
        await _cacheSingle(track, lrcText: lrcForTrack?.call(track));
        count++;
      } on Object {
        // Best-effort preload; playback/download handles transient errors.
      } finally {
        _inFlight.remove(track.id);
      }
    }
  }

  Future<void> _cacheSingle(Track track, {String? lrcText}) async {
    await cacheDir.create(recursive: true);
    final stream = await resolveStream(track);
    final codec = _codecFor(track, stream);
    final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final target = File(
      '${cacheDir.path}${Platform.pathSeparator}$safeId.$codec',
    );
    final part = File('${target.path}.part');
    if (await part.exists()) {
      await part.delete();
    }

    final req = http.Request('GET', stream.url)..headers.addAll(stream.headers);
    final resp = await _client.send(req);
    if (resp.statusCode >= 400) return;

    final sink = part.openWrite();
    try {
      await for (final chunk in resp.stream) {
        sink.add(chunk);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    await part.rename(target.path);

    File? lrcFile;
    if (lrcText != null && lrcText.trim().isNotEmpty) {
      lrcFile = File('${cacheDir.path}${Platform.pathSeparator}$safeId.lrc');
      await lrcFile.writeAsString(lrcText);
    }

    _entries[track.id] = PreloadedAudioEntry(
      trackId: track.id,
      audioFile: target,
      codec: codec,
      lrcFile: lrcFile,
    );
    await _enforceBudget();
  }

  Future<void> _enforceBudget() async {
    if (!await cacheDir.exists()) return;
    final files = <File>[];
    var total = 0;
    await for (final entity in cacheDir.list(followLinks: false)) {
      if (entity is File && !entity.path.endsWith('.part')) {
        files.add(entity);
        total += await entity.length();
      }
    }
    if (total <= maxBytes) return;
    final stats = <File, DateTime>{};
    for (final f in files) {
      stats[f] = (await f.stat()).modified;
    }
    files.sort((a, b) => stats[a]!.compareTo(stats[b]!));
    for (final f in files) {
      if (total <= maxBytes) break;
      final len = await f.length();
      await f.delete();
      total -= len;
      _entries.removeWhere((_, v) => v.audioFile.path == f.path);
    }
  }

  static String _codecFor(Track track, ResolvedStream stream) {
    final c = stream.codec?.trim().toLowerCase();
    if (c != null && c.isNotEmpty) {
      return c.startsWith('.') ? c.substring(1) : c;
    }
    final path = stream.url.path;
    final dot = path.lastIndexOf('.');
    if (dot >= 0 && dot < path.length - 1) {
      final ext = path.substring(dot + 1).toLowerCase();
      if (ext.length <= 5 && !ext.contains('/')) return ext;
    }
    return track.format?.trim().toLowerCase() ?? 'opus';
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsClient) {
      _client.close();
    }
  }
}
