import '../models/track_archive_meta.dart';

/// Persistence boundary for per-track personal archive metadata (liner notes,
/// pinned golden lyric lines, and per-track lyric video mood overrides).
abstract interface class TrackArchiveRepository {
  /// Loads all persisted archive entries keyed by `trackId`.
  Future<Map<String, TrackArchiveMeta>> loadAll();

  /// Loads the archive entry for [trackId], or `null` when absent.
  Future<TrackArchiveMeta?> getForTrack(String trackId);

  /// Inserts or replaces the archive entry for [meta.trackId].
  Future<void> upsert(TrackArchiveMeta meta);

  /// Deletes the archive entry for [trackId].
  Future<void> deleteForTrack(String trackId);
}
