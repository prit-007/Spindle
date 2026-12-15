import '../contracts/play_history_repository.dart';
import 'track.dart';

/// Data-driven shelf reason lines for Home and For You views.
abstract final class HomeShelfReasons {
  static const String jumpBackIn = 'From your last session';
  static const String quickPicks = 'Based on your recent listening';
  static const String sonicMixes = 'Built from your library';
  static const String forYouFallback = 'Built from your library';

  /// Returns a real-data reason line for the For You view based on plays in
  /// the last 7 days ending at [now], falling back to [forYouFallback] when
  /// no matching listening history exists.
  static String forYou({
    required List<PlayHistoryEntry> history,
    required List<Track> libraryTracks,
    DateTime? now,
  }) {
    final reference = (now ?? DateTime.now()).toUtc();
    final cutoff = reference.subtract(const Duration(days: 7));
    final artistByTrackId = <String, String>{
      for (final t in libraryTracks)
        if (t.artist.trim().isNotEmpty) t.id: t.artist.trim(),
    };

    final counts = <String, int>{};
    for (final entry in history) {
      final playedAt = entry.playedAt.toUtc();
      if (playedAt.isAfter(reference) || playedAt.isBefore(cutoff)) {
        continue;
      }
      final artist = artistByTrackId[entry.trackId];
      if (artist == null) continue;
      counts[artist] = (counts[artist] ?? 0) + 1;
    }

    if (counts.isEmpty) {
      return forYouFallback;
    }

    String? topArtist;
    var topCount = 0;
    for (final entry in counts.entries) {
      if (entry.value > topCount) {
        topArtist = entry.key;
        topCount = entry.value;
      }
    }
    if (topArtist == null || topCount <= 0) {
      return forYouFallback;
    }
    final timesLabel = topCount == 1 ? 'time' : 'times';
    return 'Because you played $topArtist $topCount $timesLabel this week';
  }
}
