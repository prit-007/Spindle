import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:core_data/src/audio_preload_cache.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// Lifecycle of a single offline download.
enum DownloadStatus { queued, resolving, downloading, completed, failed }

/// Immutable snapshot of a [DownloadManager] task.
final class DownloadTaskState {
  const DownloadTaskState({
    required this.trackId,
    required this.status,
    this.progress = 0.0,
    this.errorMessage,
    this.filePath,
  });

  final String trackId;
  final DownloadStatus status;
  final double progress;
  final String? errorMessage;
  final String? filePath;

  DownloadTaskState copyWith({
    DownloadStatus? status,
    double? progress,
    String? errorMessage,
    String? filePath,
  }) => DownloadTaskState(
    trackId: trackId,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    errorMessage: errorMessage ?? this.errorMessage,
    filePath: filePath ?? this.filePath,
  );
}

/// Resolves a remote plugin [Track] into a local audio file and imports it into
/// the Drift-backed local library as a first-class `sourceId: 'local'` track.
///
/// The actual stream resolution is injected so this layer never depends on
/// `plugin_host`, keeping persistence free of the sandbox.
class DownloadManager {
  DownloadManager({
    required this.resolveStream,
    required this.libraryRepository,
    required this.downloadsDir,
    this.preloadCache,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final Future<ResolvedStream> Function(Track track) resolveStream;
  final LibraryRepository libraryRepository;
  final Directory downloadsDir;
  final AudioPreloadCache? preloadCache;
  final http.Client _client;
  final bool _ownsClient;
  final _states = StreamController<DownloadTaskState>.broadcast();
  bool _disposed = false;

  /// Broadcast stream of task state transitions for UI progress rings.
  Stream<DownloadTaskState> get states => _states.stream;

  /// Resolves, streams to a `.part` file, atomically commits, and imports
  /// [track] into the local library.
  Future<DownloadTaskState> download(Track track) async {
    _emit(DownloadTaskState(trackId: track.id, status: DownloadStatus.queued));
    File? partFile;
    try {
      // Fast-path: promote preloaded audio + optional .lrc directly to library.
      final preloaded = preloadCache?.cachedAudioFor(track.id);
      if (preloaded != null) {
        final promotedStream = ResolvedStream(
          url: preloaded.audioFile.uri,
          codec: preloaded.codec,
        );
        final target = _targetFile(track, promotedStream);
        await target.parent.create(recursive: true);
        await preloaded.audioFile.copy(target.path);
        final lrc = preloaded.lrcFile;
        if (lrc != null && await lrc.exists()) {
          final lrcTargetPath = target.path.replaceAll(
            RegExp(r'\.[^.]+$'),
            '.lrc',
          );
          await lrc.copy(lrcTargetPath);
        }
        final localTrack = _localTrack(track, target, promotedStream);
        await libraryRepository.upsertTracks([localTrack]);
        final completed = DownloadTaskState(
          trackId: track.id,
          status: DownloadStatus.completed,
          progress: 1.0,
          filePath: target.path,
        );
        _emit(completed);
        return completed;
      }

      _emit(
        DownloadTaskState(trackId: track.id, status: DownloadStatus.resolving),
      );
      final stream = await resolveStream(track);

      final target = _targetFile(track, stream);
      await target.parent.create(recursive: true);
      partFile = File('${target.path}.part');
      if (await partFile.exists()) {
        await partFile.delete();
      }

      final request = http.Request('GET', stream.url)
        ..headers.addAll(stream.headers);
      final response = await _client.send(request);
      if (response.statusCode >= 400) {
        throw PluginNetworkException(
          'HTTP ${response.statusCode} while downloading "${track.title}"',
          statusCode: response.statusCode,
        );
      }

      final total = response.contentLength ?? 0;
      var received = 0;
      var lastReported = -1.0;
      _emit(
        DownloadTaskState(
          trackId: track.id,
          status: DownloadStatus.downloading,
        ),
      );

      final sink = partFile.openWrite();
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          if (progress - lastReported >= 0.01 || progress >= 1.0) {
            lastReported = progress;
            _emit(
              DownloadTaskState(
                trackId: track.id,
                status: DownloadStatus.downloading,
                progress: progress,
              ),
            );
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }

      await partFile.rename(target.path);
      final localTrack = _localTrack(track, target, stream);
      await libraryRepository.upsertTracks([localTrack]);

      final completed = DownloadTaskState(
        trackId: track.id,
        status: DownloadStatus.completed,
        progress: 1.0,
        filePath: target.path,
      );
      _emit(completed);
      return completed;
    } on Object catch (error) {
      if (partFile != null && await partFile.exists()) {
        try {
          await partFile.delete();
        } on Object catch (cleanupError) {
          // Best-effort cleanup; surface it so stuck .part files are visible.
          developer.log(
            'download cleanup: failed to remove part file '
            '"${partFile.path}": $cleanupError',
            name: 'core_data',
            level: 900, // WARNING
          );
        }
      }
      final failed = DownloadTaskState(
        trackId: track.id,
        status: DownloadStatus.failed,
        errorMessage: error.toString(),
      );
      _emit(failed);
      return failed;
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    if (_ownsClient) {
      _client.close();
    }
    unawaited(_states.close());
  }

  void _emit(DownloadTaskState state) {
    if (!_disposed && !_states.isClosed) {
      _states.add(state);
    }
  }

  File _targetFile(Track track, ResolvedStream stream) {
    final artist = _safeSegment(track.artist, fallback: 'Unknown Artist');
    final album = _safeSegment(track.album ?? '', fallback: 'Unknown Album');
    final title = _safeSegment(track.title, fallback: track.id);
    final extension = _extensionFor(track, stream);
    return File(
      '${downloadsDir.path}${Platform.pathSeparator}$artist'
      '${Platform.pathSeparator}$album'
      '${Platform.pathSeparator}$title.$extension',
    );
  }

  Track _localTrack(Track track, File file, ResolvedStream stream) => Track(
    id: track.id,
    sourceId: 'local',
    title: track.title,
    artist: track.artist,
    album: track.album,
    composer: track.composer,
    genre: track.genre,
    year: track.year,
    trackNumber: track.trackNumber,
    discNumber: track.discNumber,
    bitrate: stream.bitrateKbps ?? track.bitrate,
    sampleRate: stream.sampleRateHz ?? track.sampleRate,
    format: stream.codec ?? track.format,
    isrc: track.isrc,
    duration: track.duration,
    uri: file.uri,
    artworkUri: track.artworkUri,
    dominantColor: track.dominantColor,
    secondaryColor: track.secondaryColor,
    isExplicit: track.isExplicit,
  );

  static String _extensionFor(Track track, ResolvedStream stream) {
    final codec = stream.codec?.trim().toLowerCase();
    if (codec != null && codec.isNotEmpty) {
      return codec.startsWith('.') ? codec.substring(1) : codec;
    }
    final urlPath = stream.url.path;
    final dot = urlPath.lastIndexOf('.');
    if (dot >= 0 && dot < urlPath.length - 1) {
      final ext = urlPath.substring(dot + 1).toLowerCase();
      if (ext.length <= 5 && !ext.contains('/')) {
        return ext;
      }
    }
    final format = track.format?.trim().toLowerCase();
    if (format != null && format.isNotEmpty) {
      return format.startsWith('.') ? format.substring(1) : format;
    }
    return 'mp3';
  }

  static String _safeSegment(String raw, {required String fallback}) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^\.+'), '')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }
}
