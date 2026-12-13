import 'dart:io';

import 'package:core_domain/core_domain.dart';

import 'library_repository.dart';
import 'rust_indexer_ffi.dart';

/// Scans audio files using the native Rust `audio_indexer` library and
/// persists results to Drift.
///
/// Thumbnails are generated at index time (256×256 JPEG, deduplicated by
/// cover-art SHA-256 hash), so 463 tracks across 138 albums write only ~138
/// thumbnail files instead of 463 duplicates.
final class RustIndexerService {
  RustIndexerService({
    required this.ffi,
    required this.libraryRepository,
    required this.thumbDir,
  });

  final RustIndexerFfi ffi;
  final DriftLibraryRepository libraryRepository;
  final Directory thumbDir;

  bool _running = false;

  /// Index a single audio file at [path] and persist it to Drift.
  ///
  /// Returns the indexed [Track], or null if the file could not be indexed.
  Future<Track?> indexFile(String path) async {
    try {
      final track = ffi.indexFile(path, thumbDir: thumbDir.path);
      await libraryRepository.upsertTracks([track]);
      return track;
    } on RustIndexerException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Scan [root] recursively, indexing all supported audio files in batches.
  ///
  /// Files are processed in batches of [batchSize]. Unreadable or corrupt
  /// files are skipped without aborting the scan.
  ///
  /// Returns the number of tracks successfully indexed.
  ///
  /// [onProgress] is called with (indexed, total) after each batch.
  Future<int> scanDirectory(
    Directory root, {
    int batchSize = 100,
    void Function(int indexed, int total)? onProgress,
  }) async {
    if (_running) return 0;
    _running = true;

    var indexed = 0;
    var total = 0;

    try {
      final audioFiles = <File>[];
      await for (final entity in root.list(recursive: true)) {
        if (entity is! File) continue;
        final ext = entity.path.split('.').last.toLowerCase();
        if (_isSupported(ext)) {
          audioFiles.add(entity);
        }
      }

      total = audioFiles.length;

      for (var i = 0; i < audioFiles.length; i += batchSize) {
        final end = (i + batchSize).clamp(0, audioFiles.length);
        final batch = audioFiles.sublist(i, end);

        for (final file in batch) {
          final track = await indexFile(file.path);
          if (track != null) indexed++;
        }

        onProgress?.call(indexed, total);
      }
    } finally {
      _running = false;
    }

    return indexed;
  }

  /// Check if [extension] is a supported audio file extension.
  ///
  /// Prefers the native Rust extension list ([RustIndexerFfi.supportedExtensions])
  /// and falls back to the hardcoded set when the FFI call fails.
  bool _isSupported(String extension) {
    return _extensions.contains(extension);
  }

  Set<String> get _extensions {
    if (_nativeExtensions != null) return _nativeExtensions!;
    try {
      final native = ffi
          .supportedExtensions()
          .map((e) => e.toLowerCase().replaceAll('.', ''))
          .where((e) => e.isNotEmpty)
          .toSet();
      if (native.isNotEmpty) {
        _nativeExtensions = native;
        return native;
      }
    } on Object {
      // Fall through to the hardcoded set.
    }
    return _fallbackExtensions;
  }

  Set<String>? _nativeExtensions;

  static final Set<String> _fallbackExtensions = {
    'flac',
    'mp3',
    'ogg',
    'm4a',
    'aac',
    'wav',
    'opus',
  };

  /// Get the thumbnail directory path.
  String get thumbDirPath => thumbDir.path;
}
