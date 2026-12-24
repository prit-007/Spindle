import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'flac_metadata_reader.dart';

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

/// Resolves the default music directories for the current (or overridden) OS.
///
/// Precedence:
/// 1. `MUSIC_LIBRARY_ROOT` environment override (supports path-list separator)
/// 2. Linux `XDG_MUSIC_DIR` from `~/.config/user-dirs.dirs`
/// 3. OS Music folder (`$HOME/Music` on Linux/macOS, `%USERPROFILE%\Music` on Windows)
List<String> resolveDefaultMusicDirectories({
  String? envOverride,
  String? homeDir,
  String? xdgConfigText,
  bool? isWindows,
  bool? isLinux,
  bool? isMacOS,
}) {
  final win = isWindows ?? Platform.isWindows;
  final linux = isLinux ?? (!win && !(isMacOS ?? false) && Platform.isLinux);
  final mac = isMacOS ?? (!win && !linux && Platform.isMacOS);
  final sep = win ? ';' : ':';

  final override = envOverride ?? Platform.environment['MUSIC_LIBRARY_ROOT'];
  if (override != null && override.trim().isNotEmpty) {
    return override
        .split(sep)
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
  }

  final home =
      homeDir ??
      Platform.environment[win ? 'USERPROFILE' : 'HOME'] ??
      Platform.environment['HOME'];
  if (home == null || home.trim().isEmpty) {
    return const <String>[];
  }

  if (linux) {
    var config = xdgConfigText;
    if (config == null) {
      final configFile = File('$home/.config/user-dirs.dirs');
      if (configFile.existsSync()) {
        try {
          config = configFile.readAsStringSync();
        } on FileSystemException {
          config = null;
        }
      }
    }
    if (config != null) {
      final match = RegExp(
        r'^\s*XDG_MUSIC_DIR\s*=\s*"([^"]+)"',
        multiLine: true,
      ).firstMatch(config);
      if (match != null) {
        final raw = match.group(1)!.replaceAll(r'$HOME', home).trim();
        if (raw.isNotEmpty && raw != home) {
          return <String>[raw];
        }
      }
    }
    return <String>['$home/Music'];
  }

  if (win) {
    final trimmed = home.endsWith(r'\')
        ? home.substring(0, home.length - 1)
        : home;
    return <String>['$trimmed\\Music'];
  }

  if (mac) {
    return <String>['$home/Music'];
  }

  return const <String>[];
}

/// Scans multiple [rootPaths] sequentially, skipping duplicate paths.
Future<void> scanDirectories(
  List<String> rootPaths, {
  required void Function(List<Map<String, dynamic>>) onBatch,
}) async {
  final seen = <String>{};
  for (final rootPath in rootPaths) {
    final normalized = rootPath.trim();
    if (normalized.isEmpty || !seen.add(normalized)) {
      continue;
    }
    await scanDirectory(normalized, onBatch: onBatch);
  }
}

/// Scan [rootPath] recursively in the current isolate and emit batches of
/// track data maps to [onBatch].
///
/// Uses an explicit directory stack with `followLinks: false` so broken
/// symlinks or permission-denied subfolders on desktop never abort the scan.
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

  final stack = <Directory>[root];
  final seenPaths = <String>{};
  while (stack.isNotEmpty) {
    final currentDir = stack.removeLast();
    List<FileSystemEntity> entries;
    try {
      entries = await currentDir.list(followLinks: false).toList();
    } on FileSystemException {
      continue;
    }

    for (final entity in entries) {
      if (entity is Directory) {
        stack.add(entity);
        continue;
      }
      if (entity is! File) {
        continue;
      }
      final ext = _extensionOf(entity.path);
      if (!_audioExtensions.contains(ext)) {
        continue;
      }
      if (!seenPaths.add(entity.path)) {
        continue;
      }

      FileStat stat;
      try {
        stat = await entity.stat();
      } on FileSystemException {
        continue;
      }
      final path = entity.path;
      final uri = Uri.file(path);
      final segments = path.split(Platform.pathSeparator);
      final fileName = segments.last;
      final dot = fileName.lastIndexOf('.');
      final fallbackTitle = dot < 0 ? fileName : fileName.substring(0, dot);
      final flacMeta = ext == 'flac'
          ? await FlacMetadataReader.read(entity)
          : null;

      pending.add({
        'id': path,
        'sourceId': 'local',
        'title': flacMeta?.title ?? fallbackTitle,
        'artist': flacMeta?.artist ?? 'Unknown Artist',
        'album': flacMeta?.album,
        'genre': flacMeta?.genre,
        'year': flacMeta?.year,
        'trackNumber': flacMeta?.trackNumber,
        'discNumber': flacMeta?.discNumber,
        'sampleRate': flacMeta?.sampleRate,
        'format': ext.toUpperCase(),
        'durationMs': flacMeta?.durationMs ?? 0,
        'mtimeMs': stat.modified.millisecondsSinceEpoch,
        'byteSize': stat.size,
        'uri': uri.toString(),
        'artworkUri': flacMeta?.artworkUri,
        'isExplicit': false,
        'waveformPeaks': null,
      });

      if (pending.length >= _batchSize) {
        flush();
      }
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
