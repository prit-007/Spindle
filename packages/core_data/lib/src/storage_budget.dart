/// Represents a cached or library file considered by [StorageBudgetEnforcer].
final class StorageBudgetEntry {
  const StorageBudgetEntry({
    required this.path,
    required this.bytes,
    required this.lastAccessedAt,
    this.isLibraryFile = false,
  });

  final String path;
  final int bytes;
  final DateTime lastAccessedAt;
  final bool isLibraryFile;
}

/// Enforces a user-configurable cache storage budget (default 2 GB) by
/// evicting least-recently-used non-library cache entries.
final class StorageBudgetEnforcer {
  static const int defaultLimitBytes = 2 * 1024 * 1024 * 1024;

  /// Returns paths of cache entries to evict in LRU order so remaining
  /// non-library cache bytes are `<= limitBytes`. Library files are never
  /// returned for eviction.
  static List<String> selectEvictions(
    List<StorageBudgetEntry> entries, {
    int limitBytes = defaultLimitBytes,
  }) {
    final cacheEntries = entries.where((e) => !e.isLibraryFile).toList()
      ..sort((a, b) => a.lastAccessedAt.compareTo(b.lastAccessedAt));

    var totalCacheBytes = 0;
    for (final entry in cacheEntries) {
      totalCacheBytes += entry.bytes;
    }

    if (totalCacheBytes <= limitBytes) return const [];

    final evictions = <String>[];
    for (final entry in cacheEntries) {
      if (totalCacheBytes <= limitBytes) break;
      evictions.add(entry.path);
      totalCacheBytes -= entry.bytes;
    }
    return evictions;
  }
}
