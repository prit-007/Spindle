import '../contracts/play_history_repository.dart';
import '../services/multi_artist_parser.dart';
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
    this.topAlbums = const [],
    this.weeklyDuration = Duration.zero,
    this.weeklyTopTracks = const [],
    this.timeOfDayDurations = const {},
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

  /// Top albums by play count, most-played first.
  final List<AlbumPlay> topAlbums;

  /// Total listening duration over the last 7 days.
  final Duration weeklyDuration;

  /// Top tracks over the last 7 days, most-played first.
  final List<TrackPlay> weeklyTopTracks;

  /// Total listening duration bucketed by time of day
  /// (`Morning`, `Afternoon`, `Evening`, `Late Night`).
  final Map<String, Duration> timeOfDayDurations;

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
    final trackDurations = <String, Duration>{};
    final weeklyTrackCounts = <String, int>{};
    final weeklyTrackDurations = <String, Duration>{};
    final artistCounts = <String, int>{};
    final artistDurations = <String, Duration>{};
    final artistDisplayNames = <String, String>{};
    final albumCounts = <String, int>{};
    final albumDurations = <String, Duration>{};
    final albumDisplayNames = <String, String>{};
    final albumArtists = <String, String>{};
    final albumArtworks = <String, Uri?>{};
    final playsPerDay = <String, int>{};
    final timeOfDayDurations = <String, Duration>{
      'Morning': Duration.zero,
      'Afternoon': Duration.zero,
      'Evening': Duration.zero,
      'Late Night': Duration.zero,
    };

    var weeklyDuration = Duration.zero;
    final weekCutoff = DateTime.now().subtract(const Duration(days: 7));

    DateTime? firstPlayAt;
    DateTime? lastPlayAt;

    for (final entry in entries) {
      final playedAt = entry.playedAt.toLocal();
      final dateKey =
          '${playedAt.year.toString().padLeft(4, '0')}-'
          '${playedAt.month.toString().padLeft(2, '0')}-'
          '${playedAt.day.toString().padLeft(2, '0')}';
      playsPerDay[dateKey] = (playsPerDay[dateKey] ?? 0) + 1;

      final todBucket = _timeOfDayBucket(playedAt.hour);
      timeOfDayDurations[todBucket] =
          (timeOfDayDurations[todBucket] ?? Duration.zero) +
          entry.durationPlayed;

      final isThisWeek = !playedAt.isBefore(weekCutoff);
      if (isThisWeek) {
        weeklyDuration += entry.durationPlayed;
      }

      final track = tracksById[entry.trackId];
      if (track != null) {
        trackCounts[entry.trackId] = (trackCounts[entry.trackId] ?? 0) + 1;
        trackDurations[entry.trackId] =
            (trackDurations[entry.trackId] ?? Duration.zero) +
            entry.durationPlayed;
        if (isThisWeek) {
          weeklyTrackCounts[entry.trackId] =
              (weeklyTrackCounts[entry.trackId] ?? 0) + 1;
          weeklyTrackDurations[entry.trackId] =
              (weeklyTrackDurations[entry.trackId] ?? Duration.zero) +
              entry.durationPlayed;
        }

        final rawArtist = track.artist.trim().isNotEmpty
            ? track.artist.trim()
            : 'Unknown Artist';
        final key = MultiArtistParser.canonicalKey(rawArtist);
        if (key.isNotEmpty) {
          artistCounts[key] = (artistCounts[key] ?? 0) + 1;
          artistDurations[key] =
              (artistDurations[key] ?? Duration.zero) + entry.durationPlayed;
          final normalized = MultiArtistParser.normalizeDisplay(rawArtist);
          final existing = artistDisplayNames[key];
          if (existing == null || _preferDisplayName(normalized, existing)) {
            artistDisplayNames[key] = normalized;
          }
        }

        final albumName = (track.album ?? '').trim();
        if (albumName.isNotEmpty) {
          final albumKey = albumName.toLowerCase();
          albumCounts[albumKey] = (albumCounts[albumKey] ?? 0) + 1;
          albumDurations[albumKey] =
              (albumDurations[albumKey] ?? Duration.zero) +
              entry.durationPlayed;
          albumDisplayNames.putIfAbsent(albumKey, () => albumName);
          albumArtists.putIfAbsent(
            albumKey,
            () => track.artist.isNotEmpty ? track.artist : 'Unknown Artist',
          );
          if (albumArtworks[albumKey] == null && track.artworkUri != null) {
            albumArtworks[albumKey] = track.artworkUri;
          }
        }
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
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return (trackDurations[b.key] ?? Duration.zero).compareTo(
          trackDurations[a.key] ?? Duration.zero,
        );
      });
    final topTracks = <TrackPlay>[
      for (final entry in trackEntries.take(10))
        TrackPlay(
          trackId: entry.key,
          track: tracksById[entry.key],
          playCount: entry.value,
          totalDuration: trackDurations[entry.key] ?? Duration.zero,
        ),
    ];

    final weeklyEntries = weeklyTrackCounts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return (weeklyTrackDurations[b.key] ?? Duration.zero).compareTo(
          weeklyTrackDurations[a.key] ?? Duration.zero,
        );
      });
    final weeklyTopTracks = <TrackPlay>[
      for (final entry in weeklyEntries.take(10))
        TrackPlay(
          trackId: entry.key,
          track: tracksById[entry.key],
          playCount: entry.value,
          totalDuration: weeklyTrackDurations[entry.key] ?? Duration.zero,
        ),
    ];

    final artistEntries = artistCounts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return (artistDurations[b.key] ?? Duration.zero).compareTo(
          artistDurations[a.key] ?? Duration.zero,
        );
      });
    final topArtists = <ArtistPlay>[
      for (final entry in artistEntries.take(10))
        ArtistPlay(
          artist: artistDisplayNames[entry.key] ?? entry.key,
          playCount: entry.value,
          totalDuration: artistDurations[entry.key] ?? Duration.zero,
        ),
    ];

    final albumEntries = albumCounts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return (albumDurations[b.key] ?? Duration.zero).compareTo(
          albumDurations[a.key] ?? Duration.zero,
        );
      });
    final topAlbums = <AlbumPlay>[
      for (final entry in albumEntries.take(10))
        AlbumPlay(
          album: albumDisplayNames[entry.key] ?? entry.key,
          artist: albumArtists[entry.key] ?? 'Unknown Artist',
          playCount: entry.value,
          totalDuration: albumDurations[entry.key] ?? Duration.zero,
          artworkUri: albumArtworks[entry.key],
        ),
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
      topAlbums: topAlbums,
      weeklyDuration: weeklyDuration,
      weeklyTopTracks: weeklyTopTracks,
      timeOfDayDurations: timeOfDayDurations,
    );
  }

  static String _timeOfDayBucket(int hour) {
    if (hour >= 5 && hour < 12) return 'Morning';
    if (hour >= 12 && hour < 17) return 'Afternoon';
    if (hour >= 17 && hour < 21) return 'Evening';
    return 'Late Night';
  }

  static bool _preferDisplayName(String candidate, String existing) {
    // Prefer properly cased/punctuated names over ALL CAPS variants.
    final candidateUpper = candidate == candidate.toUpperCase();
    final existingUpper = existing == existing.toUpperCase();
    if (!candidateUpper && existingUpper) return true;
    if (candidateUpper && !existingUpper) return false;
    return candidate.length > existing.length;
  }

  @override
  String toString() =>
      'ListeningStats($totalPlays plays, ${totalDuration.inMinutes} min, $uniqueTracks tracks)';
}

/// A track with its play count and listening duration for ranking.
final class TrackPlay {
  /// Creates a [TrackPlay].
  const TrackPlay({
    required this.trackId,
    required this.track,
    required this.playCount,
    this.totalDuration = Duration.zero,
  });

  /// Stable track id.
  final String trackId;

  /// Resolved track object, may be null if track metadata is unavailable.
  final Track? track;

  /// Number of times this track was played.
  final int playCount;

  /// Total listening duration for this track.
  final Duration totalDuration;
}

/// An artist with its play count and listening duration for ranking.
final class ArtistPlay {
  /// Creates an [ArtistPlay].
  const ArtistPlay({
    required this.artist,
    required this.playCount,
    this.totalDuration = Duration.zero,
  });

  /// Artist name.
  final String artist;

  /// Number of plays attributed to this artist.
  final int playCount;

  /// Total listening duration for this artist.
  final Duration totalDuration;
}

/// An album with its play count and listening duration for ranking.
final class AlbumPlay {
  /// Creates an [AlbumPlay].
  const AlbumPlay({
    required this.album,
    required this.artist,
    required this.playCount,
    this.totalDuration = Duration.zero,
    this.artworkUri,
  });

  /// Album title.
  final String album;

  /// Primary artist name.
  final String artist;

  /// Number of plays attributed to this album.
  final int playCount;

  /// Total listening duration for this album.
  final Duration totalDuration;

  /// Representative artwork URI, if available.
  final Uri? artworkUri;
}
