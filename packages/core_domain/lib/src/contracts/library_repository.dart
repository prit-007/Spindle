import '../models/lyrics.dart';
import '../models/track.dart';

/// Persistence boundary for the local library.
abstract interface class LibraryRepository {
  /// All tracks in the library.
  Future<List<Track>> allTracks();

  /// Full-text search across the library.
  Future<List<Track>> search(String query, {int limit = 50});

  /// Insert or update tracks.
  Future<void> upsertTracks(Iterable<Track> tracks);

  /// Remove a track by domain id.
  Future<void> removeTrack(String trackId);

  /// Updates only the duration for [trackId]. No-op when the track is missing.
  Future<void> updateTrackDuration(String trackId, Duration duration);

  /// Persists extracted palette colors for [trackId] so artwork does not need
  /// to be re-analyzed on future sessions.
  Future<void> updateTrackPalette(
    String trackId,
    int dominantColor, {
    int? secondaryColor,
  });
}

/// Persistence boundary for cached lyrics.
abstract interface class LyricsRepository {
  /// Read cached lyrics, or null on a miss.
  Future<LyricsPayload?> read(Track track);

  /// Store lyrics for [track].
  Future<void> write(Track track, LyricsPayload lyrics);

  /// Record a negative lookup for cache expiry.
  Future<void> writeMiss(Track track, {required DateTime at});
}
