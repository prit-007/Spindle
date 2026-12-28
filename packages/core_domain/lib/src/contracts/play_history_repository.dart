/// A single recorded track playback event for history, stats, and radio.
final class PlayHistoryEntry {
  const PlayHistoryEntry({
    required this.trackId,
    required this.playedAt,
    this.sourceId = 'local',
    this.durationPlayed = Duration.zero,
  });

  final String trackId;
  final String sourceId;
  final DateTime playedAt;
  final Duration durationPlayed;
}

/// Persistence boundary for on-device listening history & scrobble outbox.
abstract interface class PlayHistoryRepository {
  /// Records a playback event.
  Future<void> recordPlay(PlayHistoryEntry entry);

  /// Returns recent playback events ordered newest-first.
  Future<List<PlayHistoryEntry>> recentPlays({int limit = 100});

  /// Returns total play counts keyed by `trackId`.
  Future<Map<String, int>> playCounts();

  /// Returns the earliest recorded play timestamp keyed by `trackId`.
  Future<Map<String, DateTime>> firstPlayedAt();
}
