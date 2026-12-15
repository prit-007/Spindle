import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftPlayHistoryRepository repo;

  setUp(() {
    db = openMemoryDb();
    repo = DriftPlayHistoryRepository(db);
  });

  tearDown(() => db.close());

  test(
    'records plays, returns newest-first history, and aggregates playCounts',
    () async {
      await repo.recordPlay(
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime.utc(2026, 12, 8, 10, 0),
          durationPlayed: const Duration(minutes: 3),
        ),
      );
      await repo.recordPlay(
        PlayHistoryEntry(
          trackId: 't2',
          playedAt: DateTime.utc(2026, 12, 8, 11, 0),
          durationPlayed: const Duration(minutes: 4),
        ),
      );
      await repo.recordPlay(
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime.utc(2026, 12, 8, 12, 0),
          durationPlayed: const Duration(minutes: 2),
        ),
      );

      final recent = await repo.recentPlays(limit: 10);
      expect(recent.map((e) => e.trackId).toList(), ['t1', 't2', 't1']);

      final counts = await repo.playCounts();
      expect(counts['t1'], 2);
      expect(counts['t2'], 1);
    },
  );
}
