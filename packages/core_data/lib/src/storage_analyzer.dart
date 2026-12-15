import 'dart:io';

/// Breakdown of on-disk storage consumed by player caches and media.
final class StorageUsageReport {
  /// Creates a storage breakdown report.
  const StorageUsageReport({
    required this.libraryBytes,
    required this.streamCacheBytes,
    required this.artworkCacheBytes,
    required this.orphanBytes,
    required this.orphanPaths,
  });

  final int libraryBytes;
  final int streamCacheBytes;
  final int artworkCacheBytes;
  final int orphanBytes;
  final List<String> orphanPaths;

  int get totalBytes => libraryBytes + streamCacheBytes + artworkCacheBytes;
}

/// Inspects player storage categories and cleans orphaned cache blobs.
final class StorageAnalyzer {
  const StorageAnalyzer._();

  /// Scans [libraryDir], [streamCacheDir], and [artworkCacheDir], identifying
  /// orphaned cache files not referenced in [activeCacheKeys].
  static Future<StorageUsageReport> analyze({
    Directory? libraryDir,
    Directory? streamCacheDir,
    Directory? artworkCacheDir,
    Set<String> activeCacheKeys = const {},
  }) async {
    final libraryBytes = await _dirSize(libraryDir);
    final streamBytes = await _dirSize(streamCacheDir);
    final artworkBytes = await _dirSize(artworkCacheDir);

    var orphanBytes = 0;
    final orphanPaths = <String>[];

    for (final dir in [streamCacheDir, artworkCacheDir]) {
      if (dir == null || !await dir.exists()) continue;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        final stem = name.contains('.')
            ? name.substring(0, name.lastIndexOf('.'))
            : name;
        if (!activeCacheKeys.contains(name) &&
            !activeCacheKeys.contains(stem)) {
          final len = await entity.length();
          orphanBytes += len;
          orphanPaths.add(entity.path);
        }
      }
    }

    return StorageUsageReport(
      libraryBytes: libraryBytes,
      streamCacheBytes: streamBytes,
      artworkCacheBytes: artworkBytes,
      orphanBytes: orphanBytes,
      orphanPaths: List.unmodifiable(orphanPaths),
    );
  }

  /// Deletes the orphaned files listed in [report] and returns total bytes freed.
  static Future<int> cleanOrphans(StorageUsageReport report) async {
    var freed = 0;
    for (final path in report.orphanPaths) {
      final file = File(path);
      if (await file.exists()) {
        freed += await file.length();
        await file.delete();
      }
    }
    return freed;
  }

  static Future<int> _dirSize(Directory? dir) async {
    if (dir == null || !await dir.exists()) return 0;
    var total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }
}
