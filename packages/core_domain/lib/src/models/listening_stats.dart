import '../contracts/play_history_repository.dart';
import 'track.dart';

/// Aggregate listening statistics computed from [PlayHistoryEntry] records.
///
/// All fields are pure-Dart computations — no Flutter, no `dart:io`.
final class ListeningStats {
  /// Creates stats from a list of history entries.
  const ListeningStats({
    required this.totalPlays,
    required this.totalDuration,
    required this.uniqueTracks,
    required this.uniqueArtists,
    required this.topTracks,
    required this.topArtists,
    required this.playsPerDay,
    required this.firstPlayAt,
    required this.lastPlayAt,
    required this.averageMinutesPerPlay,
  });

  /// Total number of playback events recorded.
  final int totalPlays;

  /// Total listening time across all entries.
  final Duration totalDuration;

  /// Number of distinct tracks played at least once.
  final int uniqueTracks;

  /// Number of distinct artists played at least once.
  final int uniqueArtists;

  /// Top tracks by play count, most-played first.
  final List<TrackPlay> topTracks;

  /// Top artists by play count, most-played first.
  final List<ArtistPlay> topArtists;

  /// Play count per day, keyed by ISO date string (`yyyy-MM-dd`).
  final Map<String, int> playsPerDay;

  /// Timestamp of the first recorded play, if any.
  final DateTime? firstPlayAt;

  /// Timestamp of the most recent recorded play, if any.
  final DateTime? lastPlayAt;

  /// Average listening time per play in minutes.
  final double averageMinutesPerPlay;

  /// Whether any listening history exists.
  bool get hasHistory => totalPlays > 0;

  /// Total listening time in hours, rounded to one decimal.
  double get totalHours => totalDuration.inMinutes / 60.0;

  /// Creates [ListeningStats] from raw history entries and a track lookup.
  ///
  /// [entries] are the raw [PlayHistoryEntry] records (newest-first).
  /// [tracksById] resolves track IDs to [Track] objects for naming/artwork.
  /// [periodDays] limits the plays-per-day breakdown to the last N days.
  factory ListeningStats.fromEntries({
    required List<PlayHistoryEntry> entries,
    required Map<String, Track> tracksById,
    int periodDays = 30,
  }) {
    final totalPlays = entries.length;
    final totalDuration = entries.fold<Duration>(
      Duration.zero,
      (sum, entry) => sum + entry.durationPlayed,
    );

    final trackCounts = <String, int>{};
    final artistCounts = <String, int>{};
    final playsPerDay = <String, int>{};

    DateTime? firstPlayAt;
    DateTime? lastPlayAt;

    for (final entry in entries) {
      final playedAt = entry.playedAt.toLocal();
      final dateKey =
          '${playedAt.year.toString().padLeft(4, '0')}-'
          '${playedAt.month.toString().padLeft(2, '0')}-'
          '${playedAt.day.toString().padLeft(2, '0')}';
      playsPerDay[dateKey] = (playsPerDay[dateKey] ?? 0) + 1;

      final track = tracksById[entry.trackId];
      if (track != null) {
        trackCounts[entry.trackId] = (trackCounts[entry.trackId] ?? 0) + 1;
        final artist = track.artist.isNotEmpty
            ? track.artist
            : 'Unknown Artist';
        artistCounts[artist] = (artistCounts[artist] ?? 0) + 1;
      }

      if (firstPlayAt == null) {
        firstPlayAt = playedAt;
      } else if (playedAt.isBefore(firstPlayAt)) {
        firstPlayAt = playedAt;
      }
      if (lastPlayAt == null) {
        lastPlayAt = playedAt;
      } else if (playedAt.isAfter(lastPlayAt)) {
        lastPlayAt = playedAt;
      }
    }

    final uniqueTracks = trackCounts.keys.length;
    final uniqueArtists = artistCounts.keys.length;

    final trackEntries = trackCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topTracks = <TrackPlay>[
      for (final entry in trackEntries.take(10))
        TrackPlay(
          trackId: entry.key,
          track: tracksById[entry.key],
          playCount: entry.value,
        ),
    ];

    final artistEntries = artistCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topArtists = <ArtistPlay>[
      for (final entry in artistEntries.take(10))
        ArtistPlay(artist: entry.key, playCount: entry.value),
    ];

    final averageMinutesPerPlay = totalPlays > 0
        ? totalDuration.inMilliseconds / 1000.0 / 60.0 / totalPlays
        : 0.0;

    return ListeningStats(
      totalPlays: totalPlays,
      totalDuration: totalDuration,
      uniqueTracks: uniqueTracks,
      uniqueArtists: uniqueArtists,
      topTracks: topTracks,
      topArtists: topArtists,
      playsPerDay: playsPerDay,
      firstPlayAt: firstPlayAt,
      lastPlayAt: lastPlayAt,
      averageMinutesPerPlay: averageMinutesPerPlay,
    );
  }

  @override
  String toString() =>
      'ListeningStats($totalPlays plays, ${totalDuration.inMinutes} min, $uniqueTracks tracks)';
}

/// A track with its play count for ranking.
final class TrackPlay {
  /// Creates a [TrackPlay].
  const TrackPlay({
    required this.trackId,
    required this.track,
    required this.playCount,
  });

  /// Stable track id.
  final String trackId;

  /// Resolved track object, may be null if track metadata is unavailable.
  final Track? track;

  /// Number of times this track was played.
  final int playCount;
}

/// An artist with its play count for ranking.
final class ArtistPlay {
  /// Creates an [ArtistPlay].
  const ArtistPlay({
    required this.artist,
    required this.playCount,
  });

  /// Artist name.
  final String artist;

  /// Number of plays attributed to this artist.
  final int playCount;
}
