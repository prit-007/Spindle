import 'dart:async';
import 'dart:io';
import 'dart:isolate';

/// Audio file extensions the scanner indexes locally.
const Set<String> _audioExtensions = {
  'flac',
  'mp3',
  'ogg',
  'm4a',
  'aac',
  'wav',
  'opus',
};

/// Number of tracks sent per batch from the scanner isolate.
const int _batchSize = 50;

/// Returns the lower-cased extension of [path] without the leading dot, or
/// an empty string when the file has no extension.
String _extensionOf(String path) {
  final fileName = path.split(Platform.pathSeparator).last;
  final dot = fileName.lastIndexOf('.');
  return dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
}

/// Scan [rootPath] recursively in the current isolate and emit batches of
/// track data maps to [onBatch].
///
/// Each map uses isolate-safe values only (String, int, bool), so it can be
/// sent across isolates or converted to [Track] in the receiving isolate.
///
/// Real audio decoding and RMS waveform peaks are deferred to the Rust
/// indexer (lofty + symphonia). This Dart scanner indexes file metadata and
/// leaves [waveformPeaks] null until the native indexer backfills it.
Future<void> scanDirectory(
  String rootPath, {
  required void Function(List<Map<String, dynamic>>) onBatch,
}) async {
  final root = Directory(rootPath);
  if (!await root.exists()) {
    return;
  }

  final pending = <Map<String, dynamic>>[];
  void flush() {
    if (pending.isEmpty) {
      return;
    }
    onBatch(List<Map<String, dynamic>>.from(pending));
    pending.clear();
  }

  await for (final entity in root.list(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    if (!_audioExtensions.contains(_extensionOf(entity.path))) {
      continue;
    }

    final stat = await entity.stat();
    final path = entity.path;
    final uri = Uri.file(path);
    final segments = path.split(Platform.pathSeparator);
    final fileName = segments.last;
    final dot = fileName.lastIndexOf('.');
    final title = dot < 0 ? fileName : fileName.substring(0, dot);

    pending.add({
      'id': path,
      'sourceId': 'local',
      'title': title,
      'artist': 'Unknown Artist',
      'album': null,
      'durationMs': 0,
      'mtimeMs': stat.modified.millisecondsSinceEpoch,
      'byteSize': stat.size,
      'uri': uri.toString(),
      'artworkUri': null,
      'isExplicit': false,
      'waveformPeaks': null,
    });

    if (pending.length >= _batchSize) {
      flush();
    }
  }
  flush();
}

/// Top-level isolate entry point. Receives a map with [port] and [rootPath].
Future<void> _isolateEntryPoint(Map<String, dynamic> message) async {
  final port = message['port'] as SendPort;
  final rootPath = message['rootPath'] as String;
  await scanDirectory(
    rootPath,
    onBatch: (batch) {
      port.send(batch);
    },
  );
  port.send(null); // end-of-stream sentinel
}

/// Run [scanDirectory] on a background isolate and deliver batches to [onBatch].
Future<void> runInIsolate(
  String rootPath, {
  required void Function(List<Map<String, dynamic>>) onBatch,
}) async {
  final receivePort = ReceivePort();
  await Isolate.spawn(_isolateEntryPoint, {
    'port': receivePort.sendPort,
    'rootPath': rootPath,
  });

  await for (final message in receivePort) {
    if (message == null) {
      break;
    }
    onBatch(List<Map<String, dynamic>>.from(message as List<dynamic>));
  }
}
