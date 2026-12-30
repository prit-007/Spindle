import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('OfflineDashboardRanker computes Quick Picks, Time-of-Day, and Forgotten Favorites', () {
    final now = DateTime.utc(2026, 12, 29, 22, 30); // lateNight
    const ranker = OfflineDashboardRanker();

    const tQuick = Track(
      id: 't_quick',
      title: 'Quick Hit',
      artist: 'Artist Q',
      duration: Duration(minutes: 3),
    );
    const tForgotten = Track(
      id: 't_forgot',
      title: 'Old Gem',
      artist: 'Artist F',
      duration: Duration(minutes: 4),
    );
    const tSkipped = Track(
      id: 't_skip',
      title: 'Skipped',
      artist: 'Artist S',
      duration: Duration(minutes: 3),
    );
    const tNight = Track(
      id: 't_night',
      title: 'Midnight Loop',
      artist: 'Artist N',
      duration: Duration(minutes: 3),
    );

    final history = <PlayHistoryEntry>[
      PlayHistoryEntry(
        trackId: 't_quick',
        sourceId: 'local',
        playedAt: DateTime.utc(2026, 12, 28, 14, 0),
        durationPlayed: const Duration(minutes: 3),
      ),
      PlayHistoryEntry(
        trackId: 't_quick',
        sourceId: 'local',
        playedAt: DateTime.utc(2026, 12, 27, 14, 0),
        durationPlayed: const Duration(minutes: 3),
      ),
      PlayHistoryEntry(
        trackId: 't_forgot',
        sourceId: 'local',
        playedAt: DateTime.utc(2026, 11, 10, 9, 0),
        durationPlayed: const Duration(minutes: 4),
      ),
      PlayHistoryEntry(
        trackId: 't_forgot',
        sourceId: 'local',
        playedAt: DateTime.utc(2026, 11, 5, 9, 0),
        durationPlayed: const Duration(minutes: 4),
      ),
      PlayHistoryEntry(
        trackId: 't_night',
        sourceId: 'local',
        playedAt: DateTime.utc(2026, 12, 20, 23, 0),
        durationPlayed: const Duration(minutes: 3),
      ),
    ];

    final shelves = ranker.compute(
      library: const [tQuick, tForgotten, tSkipped, tNight],
      history: history,
      earlySkippedIds: const {'t_skip'},
      now: now,
    );

    expect(shelves.quickPicks.first.id, 't_quick');
    expect(shelves.quickPicks.map((t) => t.id), isNot(contains('t_skip')));
    expect(shelves.forgottenFavorites.map((t) => t.id), ['t_forgot']);
    expect(shelves.timeOfDayPicks.first.id, 't_night');
  });
}
