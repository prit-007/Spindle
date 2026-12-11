/// Cache storage statistics from [StorageAnalyzer].
///
/// Pure-Dart computation result — no Flutter, no `dart:io`.
final class CacheStats {
  /// Creates cache statistics.
  const CacheStats({
    required this.libraryBytes,
    required this.streamCacheBytes,
    required this.artworkCacheBytes,
    required this.orphanBytes,
    required this.orphanCount,
  });

  /// Bytes used by library media files.
  final int libraryBytes;

  /// Bytes used by stream cache.
  final int streamCacheBytes;

  /// Bytes used by artwork cache.
  final int artworkCacheBytes;

  /// Bytes used by orphaned (unreferenced) cache files.
  final int orphanBytes;

  /// Number of orphaned cache files.
  final int orphanCount;

  /// Total cache bytes (stream + artwork + orphan).
  int get cacheBytes => streamCacheBytes + artworkCacheBytes + orphanBytes;

  /// Total bytes across all categories.
  int get totalBytes => libraryBytes + cacheBytes;

  /// Creates a copy with the given fields replaced.
  CacheStats copyWith({
    int? libraryBytes,
    int? streamCacheBytes,
    int? artworkCacheBytes,
    int? orphanBytes,
    int? orphanCount,
  }) =>
      CacheStats(
        libraryBytes: libraryBytes ?? this.libraryBytes,
        streamCacheBytes: streamCacheBytes ?? this.streamCacheBytes,
        artworkCacheBytes: artworkCacheBytes ?? this.artworkCacheBytes,
        orphanBytes: orphanBytes ?? this.orphanBytes,
        orphanCount: orphanCount ?? this.orphanCount,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CacheStats &&
          runtimeType == other.runtimeType &&
          libraryBytes == other.libraryBytes &&
          streamCacheBytes == other.streamCacheBytes &&
          artworkCacheBytes == other.artworkCacheBytes &&
          orphanBytes == other.orphanBytes &&
          orphanCount == other.orphanCount;

  @override
  int get hashCode => Object.hash(
    libraryBytes,
    streamCacheBytes,
    artworkCacheBytes,
    orphanBytes,
    orphanCount,
  );

  @override
  String toString() =>
      'CacheStats(library=$libraryBytes, stream=$streamCacheBytes, artwork=$artworkCacheBytes, orphan=$orphanBytes)';
}
