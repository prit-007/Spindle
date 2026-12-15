import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('ListeningStats.fromEntries', () {
    test('returns empty stats when no entries', () {
      final stats = ListeningStats.fromEntries(
        entries: const [],
        tracksById: const {},
      );

      expect(stats.totalPlays, 0);
      expect(stats.totalDuration, Duration.zero);
      expect(stats.uniqueTracks, 0);
      expect(stats.uniqueArtists, 0);
      expect(stats.topTracks, isEmpty);
      expect(stats.topArtists, isEmpty);
      expect(stats.playsPerDay, isEmpty);
      expect(stats.firstPlayAt, isNull);
      expect(stats.lastPlayAt, isNull);
      expect(stats.averageMinutesPerPlay, 0.0);
      expect(stats.hasHistory, isFalse);
      expect(stats.totalHours, 0.0);
    });

    test('computes aggregates from a single entry', () {
      final now = DateTime(2026, 6, 15, 12, 0, 0);
      final track = Track(
        id: 't1',
        title: 'Song One',
        artist: 'Artist A',
        duration: const Duration(minutes: 3),
      );
      final entries = [
        PlayHistoryEntry(
          trackId: 't1',
          sourceId: 'local',
          playedAt: now,
          durationPlayed: const Duration(minutes: 3),
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'t1': track},
      );

      expect(stats.totalPlays, 1);
      expect(stats.totalDuration, const Duration(minutes: 3));
      expect(stats.uniqueTracks, 1);
      expect(stats.uniqueArtists, 1);
      expect(stats.topTracks.length, 1);
      expect(stats.topTracks.first.trackId, 't1');
      expect(stats.topTracks.first.playCount, 1);
      expect(stats.topArtists.length, 1);
      expect(stats.topArtists.first.artist, 'Artist A');
      expect(stats.topArtists.first.playCount, 1);
      expect(stats.firstPlayAt, now.toLocal());
      expect(stats.lastPlayAt, now.toLocal());
      expect(stats.averageMinutesPerPlay, 3.0);
      expect(stats.hasHistory, isTrue);
      expect(stats.totalHours, 0.05);
    });

    test('ranks tracks by play count', () {
      final trackA = Track(id: 'a', title: 'A', artist: 'Artist X');
      final trackB = Track(id: 'b', title: 'B', artist: 'Artist Y');
      final trackC = Track(id: 'c', title: 'C', artist: 'Artist X');
      final now = DateTime(2026, 6, 15, 12, 0, 0);

      final entries = [
        PlayHistoryEntry(
          trackId: 'a',
          playedAt: now,
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 'b',
          playedAt: now,
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 'a',
          playedAt: now,
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 'a',
          playedAt: now,
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 'c',
          playedAt: now,
          durationPlayed: Duration.zero,
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'a': trackA, 'b': trackB, 'c': trackC},
      );

      expect(stats.totalPlays, 5);
      expect(stats.topTracks.length, 3);
      expect(stats.topTracks[0].trackId, 'a');
      expect(stats.topTracks[0].playCount, 3);
      expect(stats.topTracks[1].trackId, 'b');
      expect(stats.topTracks[1].playCount, 1);
      expect(stats.topTracks[2].trackId, 'c');
      expect(stats.topTracks[2].playCount, 1);

      // Artist X has 4 plays (a x3 + c x1), Artist Y has 1
      expect(stats.topArtists.length, 2);
      expect(stats.topArtists[0].artist, 'Artist X');
      expect(stats.topArtists[0].playCount, 4);
      expect(stats.topArtists[1].artist, 'Artist Y');
      expect(stats.topArtists[1].playCount, 1);
    });

    test('groups plays by day', () {
      final track = Track(id: 't1', title: 'Song', artist: 'Artist');
      final entries = [
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(2026, 6, 14, 10, 0, 0),
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(2026, 6, 14, 15, 0, 0),
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(2026, 6, 15, 10, 0, 0),
          durationPlayed: Duration.zero,
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'t1': track},
      );

      expect(stats.playsPerDay['2026-06-14'], 2);
      expect(stats.playsPerDay['2026-06-15'], 1);
      expect(stats.playsPerDay.length, 2);
    });

    test('limits top tracks and artists to 10 each', () {
      final now = DateTime(2026, 6, 15, 12, 0, 0);
      final tracksById = <String, Track>{};
      final entries = <PlayHistoryEntry>[];

      for (var i = 0; i < 15; i++) {
        final id = 't$i';
        tracksById[id] = Track(id: id, title: 'Track $i', artist: 'Artist $i');
        entries.add(
          PlayHistoryEntry(
            trackId: id,
            playedAt: now,
            durationPlayed: Duration.zero,
          ),
        );
        // Play track 0 multiple times so it's always #1
        if (i == 0) {
          entries.add(
            PlayHistoryEntry(
              trackId: id,
              playedAt: now,
              durationPlayed: Duration.zero,
            ),
          );
          entries.add(
            PlayHistoryEntry(
              trackId: id,
              playedAt: now,
              durationPlayed: Duration.zero,
            ),
          );
        }
      }

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: tracksById,
      );

      expect(stats.topTracks.length, 10);
      expect(stats.topArtists.length, 10);
      expect(stats.topTracks.first.trackId, 't0');
      expect(stats.topTracks.first.playCount, 3);
    });

    test('default periodDays is 30', () {
      final track = Track(id: 't1', title: 'Song', artist: 'Artist');
      final entries = [
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime.now().subtract(const Duration(days: 10)),
          durationPlayed: Duration.zero,
        ),
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime.now().subtract(const Duration(days: 40)),
          durationPlayed: Duration.zero,
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'t1': track},
      );

      // Both plays count toward totalPlays and rankings (all-time)
      expect(stats.totalPlays, 2);
      expect(stats.topTracks.first.playCount, 2);
    });

    test('handles unknown artist gracefully', () {
      final track = Track(id: 't1', title: 'Song', artist: '');
      final entries = [
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(2026, 6, 15, 12, 0, 0),
          durationPlayed: Duration.zero,
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'t1': track},
      );

      expect(stats.topArtists.first.artist, 'Unknown Artist');
      expect(stats.topArtists.first.playCount, 1);
    });

    test('toString includes key stats', () {
      final track = Track(id: 't1', title: 'Song', artist: 'Artist');
      final entries = [
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(2026, 6, 15, 12, 0, 0),
          durationPlayed: const Duration(minutes: 5),
        ),
      ];

      final stats = ListeningStats.fromEntries(
        entries: entries,
        tracksById: {'t1': track},
      );

      expect(stats.toString(), contains('1 plays'));
      expect(stats.toString(), contains('1 tracks'));
    });
  });
}
