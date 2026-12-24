import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('ListeningStats merges fuzzy artist names (AR RAHMAN / A.R. Rahman) and computes albums, weekly & time-of-day stats', () {
    final now = DateTime.now();
    final t1 = Track(
      id: 't1',
      title: 'Kun Faya Kun',
      artist: 'A.R. Rahman',
      album: 'Rockstar',
      duration: const Duration(minutes: 7),
    );
    final t2 = Track(
      id: 't2',
      title: 'Jai Ho',
      artist: 'AR RAHMAN',
      album: 'Slumdog Millionaire',
      duration: const Duration(minutes: 5),
    );

    final morning = DateTime(now.year, now.month, now.day, 9, 0);
    final night = DateTime(now.year, now.month, now.day, 23, 0);

    final stats = ListeningStats.fromEntries(
      entries: [
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: morning,
          durationPlayed: const Duration(minutes: 6),
        ),
        PlayHistoryEntry(
          trackId: 't2',
          playedAt: night,
          durationPlayed: const Duration(minutes: 4),
        ),
      ],
      tracksById: {'t1': t1, 't2': t2},
    );

    expect(stats.uniqueArtists, 1);
    expect(stats.topArtists.single.playCount, 2);
    expect(stats.topArtists.single.totalDuration, const Duration(minutes: 10));
    expect(stats.topAlbums, hasLength(2));
    expect(stats.weeklyDuration, const Duration(minutes: 10));
    expect(stats.timeOfDayDurations['Morning'], const Duration(minutes: 6));
    expect(stats.timeOfDayDurations['Late Night'], const Duration(minutes: 4));
  });
}
